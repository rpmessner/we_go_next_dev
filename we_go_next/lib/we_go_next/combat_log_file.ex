defmodule WeGoNext.CombatLogFile do
  @moduledoc """
  Tracks combat log files and their parsing progress.
  Enables incremental parsing by remembering where we stopped.
  """
  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias WeGoNext.Accounts.User
  alias WeGoNext.Bronze.{FileFingerprint, FingerprintLifecycle}
  alias WeGoNext.Repo

  @sources [:live, :warcraftlogs_archive]
  @archive_prefix "Archive-WoWCombatLog-"

  @doc """
  Returns the combat-log creation timestamp embedded in a live or archive filename.

  This is the canonical date for ordering logs. Filesystem modification and parse
  timestamps describe operational activity and must not change raid-night order.
  """
  def filename_datetime(path_or_filename) do
    filename = Path.basename(path_or_filename)

    case Regex.run(
           ~r/^(?:Archive-)?WoWCombatLog-(\d{2})(\d{2})(\d{2})_(\d{2})(\d{2})(\d{2})\.txt$/,
           filename
         ) do
      [_, month, day, year, hour, minute, second] ->
        with {month, ""} <- Integer.parse(month),
             {day, ""} <- Integer.parse(day),
             {year, ""} <- Integer.parse(year),
             {hour, ""} <- Integer.parse(hour),
             {minute, ""} <- Integer.parse(minute),
             {second, ""} <- Integer.parse(second),
             {:ok, datetime} <-
               NaiveDateTime.new(2000 + year, month, day, hour, minute, second) do
          datetime
        else
          _ -> nil
        end

      _ ->
        nil
    end
  end

  schema "combat_log_files" do
    field(:file_path, :string)
    field(:file_size, :integer)
    field(:file_mtime, :utc_datetime)
    field(:last_parsed_byte, :integer, default: 0)
    field(:last_parsed_at, :utc_datetime)
    # A resumable force-reimport cursor; last_parsed_byte remains a high-water mark.
    field(:reparse_from_byte, :integer)

    field(:source, Ecto.Enum,
      values: [live: "live", warcraftlogs_archive: "warcraftlogs_archive"],
      default: :live
    )

    field(:head_sha256, :string)
    field(:head_bytes, :integer)
    field(:warcraft_logs_report_url, :string)
    field(:warcraft_logs_report_code, :string)
    field(:warcraft_logs_fight_id, :integer)
    field(:warcraft_logs_linked_at, :utc_datetime_usec)
    field(:watch_enabled, :boolean, default: false)
    field(:raid_night_name, :string)

    belongs_to(:user, User)
    has_many(:encounters, WeGoNext.Encounters.Encounter)

    timestamps()
  end

  @doc false
  def changeset(combat_log_file, attrs) do
    combat_log_file
    |> cast(attrs, [
      :file_path,
      :file_size,
      :file_mtime,
      :last_parsed_byte,
      :last_parsed_at,
      :source,
      :head_sha256,
      :head_bytes,
      :warcraft_logs_report_url,
      :warcraft_logs_report_code,
      :warcraft_logs_fight_id,
      :warcraft_logs_linked_at,
      :user_id,
      :watch_enabled,
      :raid_night_name
    ])
    |> validate_required([:file_path, :user_id, :source])
    |> validate_inclusion(:source, @sources)
    |> validate_format(:head_sha256, ~r/\A[0-9a-f]{64}\z/)
    |> validate_number(:head_bytes, greater_than_or_equal_to: 0, less_than_or_equal_to: 4096)
    |> check_constraint(:head_bytes, name: :combat_log_files_head_bytes_check)
    |> unique_constraint(:file_path)
    |> check_constraint(:source, name: :combat_log_files_source_check)
  end

  def raid_night_name(%__MODULE__{raid_night_name: name, file_path: path}) do
    case String.trim(name || "") do
      "" -> default_raid_night_name(path)
      name -> name
    end
  end

  def default_raid_night_name(path) do
    case filename_datetime(path) do
      %NaiveDateTime{} = datetime -> "Raid Night — #{Calendar.strftime(datetime, "%b %d, %Y")}"
      nil -> "Raid Night"
    end
  end

  @doc """
  Checks if the file has new content since last parse.
  Returns true if file size or mtime has changed.
  """
  def has_new_content?(%__MODULE__{} = clf) do
    case WeGoNext.Bronze.LogPath.stat(clf) do
      {:ok, %{size: size, mtime: mtime}} ->
        mtime_dt = NaiveDateTime.from_erl!(mtime) |> DateTime.from_naive!("Etc/UTC")
        size > clf.file_size or DateTime.compare(mtime_dt, clf.file_mtime) == :gt

      {:error, _} ->
        false
    end
  end

  @doc """
  Checks if the log file has been partially imported (interrupted import).
  Returns true if we've started parsing but haven't reached the end of the file.
  """
  def partially_imported?(%__MODULE__{} = clf) do
    case WeGoNext.Bronze.LogPath.stat(clf) do
      {:ok, %{size: disk_size}} ->
        parsed = clf.last_parsed_byte || 0
        # Partially imported if we've parsed something but not everything
        parsed > 0 and parsed < disk_size

      {:error, _} ->
        false
    end
  end

  @doc """
  Checks if the log file has been fully imported up to current disk size.
  """
  def fully_imported?(%__MODULE__{} = clf) do
    case WeGoNext.Bronze.LogPath.stat(clf) do
      {:ok, %{size: disk_size}} ->
        parsed = clf.last_parsed_byte || 0
        parsed >= disk_size

      {:error, _} ->
        false
    end
  end

  @doc """
  Creates attrs from a file path by reading file metadata.
  """
  def attrs_from_file(file_path, user_id, opts \\ []) do
    source = Keyword.get(opts, :source, source_from_path(file_path))

    with {:ok, %{size: size, mtime: mtime}} <- File.stat(file_path),
         {:ok, head} <- FileFingerprint.read(file_path) do
      mtime_dt = NaiveDateTime.from_erl!(mtime) |> DateTime.from_naive!("Etc/UTC")

      {:ok,
       %{
         file_path: file_path,
         file_size: size,
         file_mtime: mtime_dt,
         source: source,
         head_sha256: head.head_sha256,
         head_bytes: head.head_bytes,
         user_id: user_id,
         last_parsed_byte: 0
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Refreshes an empty/short head under the ingest writer lock; full and unknown legacy heads stay fixed."
  def refresh_fingerprint(%__MODULE__{} = file) do
    with {:ok, path} <- WeGoNext.Bronze.LogPath.resolve(file), do: refresh_fingerprint(file, path)
  end

  def refresh_fingerprint(%__MODULE__{} = file, path) do
    state = FingerprintLifecycle.state(file)
    {:ok, _, _, effects} = FingerprintLifecycle.step(state, :refresh, %{head_bytes: nil})
    refresh_fingerprint(effects, state, file, path)
  end

  defp refresh_fingerprint([], _state, file, _path), do: {:ok, file}

  defp refresh_fingerprint([:read_head], state, file, path) do
    with {:ok, head} <- FileFingerprint.read(path),
         {:ok, _, _, [:store]} <- FingerprintLifecycle.step(state, :refresh, head) do
      update_file_identity(file, head)
    end
  end

  @doc "Updates bronze identity and existing gold provenance atomically without changing pull IDs or document keys."
  def update_file_identity(%__MODULE__{} = file, attrs) do
    Repo.transaction(fn ->
      updated = file |> Ecto.Changeset.change(attrs) |> Repo.update!()

      if updated.head_sha256 != file.head_sha256 do
        # Keep pull IDs, facts, derivation stamps and durable document keys intact.
        Repo.update_all(provenance_query(file), set: [source_head_sha256: updated.head_sha256])
      end

      updated
    end)
  end

  defp provenance_query(file) do
    query = from(d in WeGoNext.Gold.DimEncounter, where: d.source_file_path == ^file.file_path)

    if is_nil(file.head_sha256),
      do: where(query, [d], is_nil(d.source_head_sha256)),
      else: where(query, [d], d.source_head_sha256 == ^file.head_sha256)
  end

  defp source_from_path(file_path) do
    if file_path |> Path.basename() |> String.starts_with?(@archive_prefix) do
      :warcraftlogs_archive
    else
      :live
    end
  end
end
