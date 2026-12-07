// Read-only, administrator-only view of tasks across all accounts.

using Microsoft.Data.Sqlite;

namespace PamBackend;

public record AdminTask(
    long Id, string Title, string Description, string Priority, string Status,
    long SourceLocationId, string SourceLocationName,
    long DestinationLocationId, string DestinationLocationName,
    long AssigneeId, string DueAt, string CreatedAt, string UpdatedAt,
    string? CompletedAt, long OwnerId, string OwnerName, string OwnerEmail);

public static class AdminTasks
{
    private const string Joins = """
        FROM tasks t
        JOIN users owner ON owner.id = t.user_id
        JOIN locations source ON source.id = t.source_location_id
        JOIN locations destination ON destination.id = t.destination_location_id
        """;

    /// <summary>
    /// GET /admin/tasks?page=1&amp;limit=50&amp;search=&amp;status=.
    /// Returns all users' tasks. Authorization is enforced by endpoint filters.
    /// </summary>
    public static IResult List(HttpContext context,
        int page = 1, int limit = 50, string search = "", string? status = null)
    {
        page = Math.Max(page, 1);
        limit = Math.Clamp(limit, 1, 100);
        search = Errors.Trimmed(search) ?? "";
        status = Errors.Trimmed(status);
        if (status is not null && status is not ("new" or "in_progress" or "paused" or "completed"))
            return Errors.Validation("status must be new, in_progress, paused or completed");

        const string where = """
            ($status IS NULL OR t.status = $status)
            AND ($search = '' OR t.title LIKE $pattern OR t.description LIKE $pattern
                 OR owner.name LIKE $pattern OR owner.email LIKE $pattern)
            """;
        var pattern = $"%{search}%";

        using var conn = Db.Open();
        using var count = conn.Cmd(
            $"SELECT COUNT(*) {Joins} WHERE {where}",
            ("$status", status), ("$search", search), ("$pattern", pattern));
        var total = (long)count.ExecuteScalar()!;

        var items = new List<AdminTask>();
        using var command = conn.Cmd($"""
            SELECT t.id, t.title, t.description, t.priority, t.status,
                   t.source_location_id, source.name,
                   t.destination_location_id, destination.name,
                   t.assignee_id, t.due_at, t.created_at, t.updated_at,
                   t.completed_at, owner.id, owner.name, owner.email
            {Joins}
            WHERE {where}
            ORDER BY t.id DESC
            LIMIT $limit OFFSET $offset
            """,
            ("$status", status), ("$search", search), ("$pattern", pattern),
            ("$limit", limit), ("$offset", (page - 1) * limit));
        using var reader = command.ExecuteReader();
        while (reader.Read())
        {
            items.Add(new AdminTask(
                reader.GetInt64(0), reader.GetString(1), reader.GetString(2),
                reader.GetString(3), reader.GetString(4), reader.GetInt64(5),
                reader.GetString(6), reader.GetInt64(7), reader.GetString(8),
                reader.GetInt64(9), reader.GetString(10), reader.GetString(11),
                reader.GetString(12), reader.IsDBNull(13) ? null : reader.GetString(13),
                reader.GetInt64(14), reader.GetString(15), reader.GetString(16)));
        }
        return Results.Json(new { items, page, limit, total });
    }
}
