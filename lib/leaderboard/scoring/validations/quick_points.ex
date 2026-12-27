defmodule Leaderboard.Scoring.Validations.QuickPoints do
  @moduledoc "One to six different amounts, none of them zero."
  use Ash.Resource.Validation

  @impl true
  def validate(changeset, _opts, _context) do
    points = Ash.Changeset.get_attribute(changeset, :quick_points) || []

    if length(points) in 1..6 and 0 not in points and Enum.uniq(points) == points do
      :ok
    else
      {:error, field: :quick_points, message: "must be one to six different amounts, not zero"}
    end
  end
end
