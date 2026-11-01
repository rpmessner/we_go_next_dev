defmodule WeGoNext.Analysis do
  @moduledoc "Analysis sessions and recorded, bounded Tool calls, separate from the medallion."
  import Ecto.Query
  alias WeGoNext.Repo

  alias WeGoNext.Analysis.{
    Arguments,
    Executor,
    Startup,
    Registry,
    Result,
    Session,
    ToolCall,
    Verdict
  }

  def start_session(args \\ %{}), do: Startup.start(args)

  @doc "Starts a supervised headless question. Scope uses log/boss and optional pull ids; model is an operator choice."
  def ask(scope, text, opts \\ [])
      when is_map(scope) and is_binary(text) and byte_size(text) > 0 do
    with :ok <- question_scope(scope),
         {:ok, parent} <- question_parent(scope, opts),
         {:ok, session} <- question_session(scope, opts),
         :ok <- bound_session_scope(scope, session, opts),
         {:ok, _adapter} <-
           WeGoNext.Analysis.Provider.adapter(Keyword.get(opts, :model, session.model)),
         {:ok, opts} <- WeGoNext.Analysis.Provider.question_options(session.model, opts) do
      model = Keyword.get(opts, :model, session.model)

      if model != session.model do
        {:error, "Model must match this Analysis session's operator choice"}
      else
        with {:ok, question} <- persist_question(session, scope, text, model, parent, opts) do
          if Keyword.get(opts, :subscribe, false), do: subscribe_question(question.id)

          case DynamicSupervisor.start_child(
                 WeGoNext.Analysis.QuestionSupervisor,
                 {WeGoNext.Analysis.QuestionRunner, {question, session, opts}}
               ) do
            {:ok, pid} ->
              {:ok, question, pid}

            {:error, _} ->
              WeGoNext.Analysis.QuestionRunner.fail_start(question, opts)
              {:error, "Could not start question process"}
          end
        end
      end
    end
  end

  defp bound_session_scope(scope, session, opts) do
    if Keyword.has_key?(opts, :session_id) and
         to_string(scope["log"]) != to_string(session.combat_log_file_id),
       do: {:error, "Question scope must match its Analysis session's log"},
       else: :ok
  end

  defp question_scope(%{"log" => log}) when is_integer(log) and log > 0, do: :ok

  defp question_scope(%{"log" => log}) when is_binary(log) do
    if String.trim(log) == "", do: question_scope(%{}), else: :ok
  end

  defp question_scope(_), do: {:error, "Every question needs an explicit log scope"}

  defp question_parent(scope, opts) do
    case Keyword.get(opts, :parent_question_id) do
      nil ->
        {:ok, nil}

      id ->
        with {:ok, id} <- Ecto.UUID.cast(id),
             %{scope: ^scope, state: state} = parent <- get_question(id),
             true <- state in ~w(answered judged) do
          {:ok, parent}
        else
          _ -> {:error, "A follow-up must keep its answered parent's scope"}
        end
    end
  end

  defp persist_question(session, scope, text, model, parent, opts) do
    Repo.transaction(fn ->
      question =
        Repo.insert!(%WeGoNext.Analysis.Question{
          session_id: session.id,
          scope: Map.put(scope, "log", session.combat_log_file_id),
          text: text,
          model: model,
          lifecycle: WeGoNext.Analysis.QuestionLifecycle.initial(opts),
          parent_question_id: parent && parent.id
        })

      record_parent_context(question, parent)
      question
    end)
  end

  defp record_parent_context(_, nil), do: :ok

  defp record_parent_context(question, parent) do
    branch =
      WeGoNext.Analysis.Page.lineage(
        WeGoNext.Analysis.Page.questions(%{id: question.scope["log"]}),
        parent
      )

    for ancestor <- branch,
        {role, text} <- [
          {"user",
           "Previous question: " <>
             ancestor.text <>
             "\nThe prior answer is context, not verified evidence. Re-check claims with Tools in this question's scope."},
          {"assistant", ancestor.answer || ""}
        ] do
      Repo.insert!(%WeGoNext.Analysis.Message{
        session_id: question.session_id,
        question_id: question.id,
        role: role,
        content: [%{"type" => "text", "text" => text}]
      })
    end
  end

  @doc "Configured operator-selectable model ids. Existing sessions retain their chosen model."
  def models, do: WeGoNext.Analysis.Provider.models()

  def get_question(id), do: Repo.get(WeGoNext.Analysis.Question, id)

  def question_event(id, event, opts \\ []),
    do: WeGoNext.Analysis.QuestionRunner.event(id, event, opts)

  def subscribe_question(id), do: WeGoNext.Analysis.QuestionRunner.subscribe(id)

  defp question_session(scope, opts) do
    case Keyword.get(opts, :session_id) do
      nil ->
        args = scope |> Map.take(["log", "boss"]) |> Map.new(fn {k, v} -> {k, to_string(v)} end)

        model = Keyword.get(opts, :model, WeGoNext.Analysis.Provider.default_model())

        with {:ok, _adapter} <- WeGoNext.Analysis.Provider.adapter(model),
             {:ok, session} <- start_session(args) do
          session
          |> Ecto.Changeset.change(model: model)
          |> Repo.update()
        end

      id ->
        case find_session(id) do
          nil ->
            {:error, "Unknown Analysis session"}

          session ->
            books =
              WeGoNext.Analysis.Playbooks.for_boss(
                WeGoNext.Analysis.Playbooks.load(),
                session.boss,
                WeGoNext.Analysis.ReadModel.pulls(session)
              )

            {:ok, %{session | playbooks: books}}
        end
    end
  end

  def call_tool(name, args) when is_binary(name) and is_map(args) do
    start = System.monotonic_time(:millisecond)
    session = find_session(args["session_id"])
    outcome = invoke(Registry.fetch(name), args, session)
    session = started_session(name, session, outcome)
    {result, error} = recorded_result(outcome)
    duration_ms = System.monotonic_time(:millisecond) - start
    record_playbook_load(name, session, outcome)

    {:ok, question} =
      Repo.transaction(fn ->
        question = record_verdict(name, outcome, session)

        Repo.insert!(%ToolCall{
          session_id: session && session.id,
          tool: name,
          args: args,
          result: result,
          result_size: byte_size(Jason.encode!(result)),
          duration_ms: duration_ms,
          truncated: Map.get(result, :truncated, false),
          error: error,
          called_at: DateTime.utc_now()
        })

        question
      end)

    if is_struct(question, WeGoNext.Analysis.Question),
      do: WeGoNext.Analysis.QuestionRunner.notify_snapshot(question)

    outcome
  rescue
    _ -> {:error, "Tool call could not be recorded"}
  end

  defp record_playbook_load("get_playbook", session, {:ok, result}) do
    Repo.transaction(fn ->
      current = Repo.one!(from(s in Session, where: s.id == ^session.id, lock: "FOR UPDATE"))

      loaded =
        Enum.map(result.evidence, &%{"id" => &1.playbook_id, "git_commit" => &1.git_commit})

      books = Enum.uniq(current.loaded_playbooks ++ loaded)
      current |> Ecto.Changeset.change(loaded_playbooks: books) |> Repo.update!()
    end)
  end

  defp record_playbook_load(_, _, _), do: :ok

  defp started_session("start_session", _, {:ok, %{data: %{session_id: id}}}),
    do: find_session(id)

  defp started_session(_, session, _), do: session

  defp record_verdict("record_verdict", {:ok, %{data: data}}, session) do
    question = record_question_verdict(session, data)

    Repo.insert!(%Verdict{
      session_id: session.id,
      question_id: if(is_struct(question, WeGoNext.Analysis.Question), do: question.id),
      answer: data["answer"],
      verdict: data["verdict"],
      correction: data["correction"],
      recorded_at: DateTime.utc_now()
    })

    question
  end

  defp record_verdict(_, _, _), do: :ok

  defp record_question_verdict(session, data) do
    questions =
      Repo.all(
        from(q in WeGoNext.Analysis.Question,
          where: q.session_id == ^session.id,
          lock: "FOR UPDATE"
        )
      )

    matches =
      case data["question_id"] do
        nil -> Enum.filter(questions, &(&1.answer == data["answer"]))
        id -> Enum.filter(questions, &(&1.id == id))
      end

    case {questions, matches, data["question_id"]} do
      {[], _, nil} -> :ok
      {_, [question], _} -> WeGoNext.Analysis.QuestionRunner.record_verdict_snapshot!(question)
      _ -> Repo.rollback(:ambiguous_question_verdict)
    end
  end

  defp invoke(nil, _, _), do: {:error, "Unknown Tool"}

  defp invoke(WeGoNext.Analysis.Tools.StartSession = tool, args, _),
    do: execute_tool(tool, args, nil)

  defp invoke(_, _, nil), do: {:error, "Unknown Analysis session; invoke analysis-session first"}

  defp invoke(tool, args, session), do: execute_tool(tool, args, session)

  defp execute_tool(tool, args, session) do
    with :ok <- Arguments.validate(args, tool.input_schema()),
         {:ok, result} <- Executor.run(tool, args, session),
         true <- valid_envelope?(result) do
      {:ok, result}
    else
      false -> {:error, "Tool returned an invalid or oversized result"}
      {:error, _} = error -> error
      _ -> {:error, "Tool returned an invalid result"}
    end
  rescue
    _ -> {:error, "Tool returned an invalid result"}
  end

  defp valid_envelope?(result) when is_map(result) do
    Map.has_key?(result, :data) and is_list(result[:evidence]) and is_boolean(result[:truncated]) and
      (is_nil(result[:next_cursor]) or is_binary(result[:next_cursor])) and
      byte_size(Jason.encode!(result)) <= Result.cap()
  end

  defp valid_envelope?(_), do: false

  defp find_session(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(Session, uuid)
      :error -> nil
    end
  end

  defp recorded_result({:ok, result}), do: {result, nil}

  defp recorded_result({:error, reason}), do: {error_result(reason), reason}

  def error_result(reason),
    do: %{data: nil, evidence: [], truncated: false, next_cursor: nil, error: reason}
end
