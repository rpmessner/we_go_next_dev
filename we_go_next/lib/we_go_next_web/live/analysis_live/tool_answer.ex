defmodule WeGoNextWeb.AnalysisLive.ToolAnswer do
  @moduledoc "Readable deterministic results without turning observations into model judgments."
  use WeGoNextWeb, :html

  def decode(%{question: %{lifecycle: %{"kind" => "builtin"}}, text: text}) do
    case Jason.decode(text) do
      {:ok, result} when is_map(result) -> result
      _ -> nil
    end
  end

  def decode(_), do: nil

  attr(:result, :map, required: true)

  def answer(assigns) do
    ~H"""
    <article id="analysis-answer" role="tabpanel" aria-label="Answer" class="mt-5 space-y-4 text-sm">
      <p class="text-zinc-400">Deterministic Tool result · 0 model calls. These are recorded observations, not proof of causation.</p>
      <p :if={@result["error"]} role="alert" class="break-words text-red-300">{@result["error"]}</p>
      <p :if={@result["truncated"]} role="status" class="rounded-lg border border-amber-700 p-3 text-amber-200">Incomplete result: this Tool returned only one page. Do not treat these rows as full coverage. The recorded continuation is available under What it checked → Raw calls.</p>
      <.value data={@result["data"]} />
    </article>
    """
  end

  attr(:data, :any, required: true)

  def value(%{data: data} = assigns) when is_map(data) do
    ~H"""
    <dl class="min-w-0 divide-y divide-zinc-700 rounded-lg border border-zinc-700 px-3">
      <div :for={{key, value} <- Enum.sort(@data)} class="min-w-0 py-3">
        <dt class="mb-2 break-words text-xs font-medium text-zinc-400">{label(key)}</dt>
        <dd class="min-w-0 break-words text-zinc-200"><.value data={value} /></dd>
      </div>
    </dl>
    """
  end

  def value(%{data: data} = assigns) when is_list(data) do
    ~H"""
    <p :if={@data == []} class="text-zinc-400">No rows returned. Missing or stale data is not proof of good play.</p>
    <div :if={@data != []} class="min-w-0 space-y-3"><.value :for={row <- @data} data={row} /></div>
    """
  end

  def value(assigns) do
    ~H"""
    <span class="break-words">{scalar(@data)}</span>
    """
  end

  defp scalar("stale_silver_deaths"),
    do: "Death observations are stale. Force reimport this log before trusting this result."

  defp scalar("missing_or_stale_gold"),
    do: "Wipe-cause facts are missing or stale. Rebuild this log before trusting this result."

  defp scalar(nil), do: "Unknown / not recorded"
  defp scalar(true), do: "Yes"
  defp scalar(false), do: "No"
  defp scalar(value), do: to_string(value)
  defp label(key), do: key |> to_string() |> String.replace("_", " ") |> String.capitalize()
end
