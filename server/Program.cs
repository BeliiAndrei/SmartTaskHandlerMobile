// PAM backend template - .NET (Minimal API) port.
//
// Start:  dotnet run
// Env:    PORT / WEBSITES_PORT / ASPNETCORE_HTTP_PORTS (default 8080),
//         JWT_SECRET (default dev-secret-change-me),
//         DATA_DIR    - folder for app.db + uploads/ (default: working dir),
//         ADMIN_EMAILS - comma-separated emails promoted to 'administrator'.

using PamBackend;

// Azure App Service (Linux) injects the internal port as PORT or WEBSITES_PORT;
// other hosts use ASPNETCORE_HTTP_PORTS. Locally nothing is set -> 8080.
static string? FirstEnv(params string[] names) => names
    .Select(Environment.GetEnvironmentVariable)
    .FirstOrDefault(value => !string.IsNullOrWhiteSpace(value));

var port = FirstEnv("PORT", "WEBSITES_PORT", "ASPNETCORE_HTTP_PORTS") ?? "8080";

// On Azure only /home survives a restart or a redeploy, so the SQLite file and
// the uploaded bytes must live there (DATA_DIR=/home/data). Locally the
// variable is unset and both stay next to the sources, as before.
var dataDir = Environment.GetEnvironmentVariable("DATA_DIR");
if (!string.IsNullOrWhiteSpace(dataDir)) Directory.CreateDirectory(dataDir);
var dbPath = string.IsNullOrWhiteSpace(dataDir)
    ? "app.db" : Path.Combine(dataDir, "app.db");
var uploadsPath = string.IsNullOrWhiteSpace(dataDir)
    ? "uploads" : Path.Combine(dataDir, "uploads");

var builder = WebApplication.CreateBuilder(args);

// Permissive CORS so a Flutter *web* build can call the API during the labs.
builder.Services.AddCors(options => options.AddDefaultPolicy(policy =>
    policy.AllowAnyOrigin().AllowAnyMethod().AllowAnyHeader()));

// Make binding failures (malformed JSON body, unparseable parameters) THROW
// instead of writing a bare 400 - our error middleware then answers with the
// contract shape {"error":{"code":"VALIDATION_ERROR",...}}.
builder.Services.Configure<RouteHandlerOptions>(o => o.ThrowOnBadRequest = true);

var app = builder.Build();

app.Use(Errors.HandleExceptions); // must be first, so it wraps everything
app.UseCors();
// No UseHttpsRedirection() on purpose: plain HTTP for local lab use.

Db.Init(dbPath);            // creates app.db + schema on first start
Files.InitStorage(uploadsPath); // creates uploads/ on first start

// Registration always creates a 'user'. On a cloud host there is no shell to
// run UPDATE against the database, so the admin accounts are named by env
// instead: every email listed in ADMIN_EMAILS is promoted on each start (the
// account still has to be registered through /auth/register first).
Db.PromoteAdmins(Environment.GetEnvironmentVariable("ADMIN_EMAILS"));

app.MapGet("/health", () => Results.Json(new { status = "ok" }));
app.MapPost("/auth/register", Auth.Register);
app.MapPost("/auth/login", Auth.Login);
app.MapGet("/me", Auth.Me).AddEndpointFilter(Auth.RequireAuth);

// Notes: the example entity. Register your own routes the same way.
var notes = app.MapGroup("/notes").AddEndpointFilter(Auth.RequireAuth);
notes.MapGet("", Notes.List);
notes.MapPost("", Notes.Create);
notes.MapGet("/{id:long}", Notes.GetOne);
notes.MapPut("/{id:long}", Notes.Update);
notes.MapDelete("/{id:long}", Notes.Delete);

// Shared warehouse location catalogue. Every reader must have a valid token.
var locations = app.MapGroup("/locations").AddEndpointFilter(Auth.RequireAuth);
locations.MapGet("", Locations.List);
locations.MapGet("/{id:long}", Locations.GetOne);

// Warehouse tasks follow the Notes CRUD pattern, including per-user ownership.
var tasks = app.MapGroup("/tasks").AddEndpointFilter(Auth.RequireAuth);
tasks.MapGet("", WarehouseTasks.List);
tasks.MapPost("", WarehouseTasks.Create);
tasks.MapGet("/{id:long}", WarehouseTasks.GetOne);
tasks.MapPut("/{id:long}", WarehouseTasks.Update);
tasks.MapDelete("/{id:long}", WarehouseTasks.Delete);
tasks.MapPatch("/{id:long}/status", WarehouseTasks.ChangeStatus);
tasks.MapGet("/{id:long}/history", WarehouseTasks.History);
tasks.MapPost("/{id:long}/qr-confirmation", WarehouseTasks.ConfirmDestination);

app.MapGet("/profile", Auth.Profile).AddEndpointFilter(Auth.RequireAuth);
app.MapGet("/admin/users", Auth.ListOtherUsers).AddEndpointFilter(Auth.RequireAuth);
app.MapGet("/admin/tasks", AdminTasks.List)
    .AddEndpointFilter(Auth.RequireAuth)
    .AddEndpointFilter(Auth.RequireAdministrator);

app.MapPost("/files", Files.Upload).AddEndpointFilter(Auth.RequireAuth);
app.MapGet("/files/{id:long}", Files.Download); // public on purpose (images by URL)

// Any unknown route -> 404 in the standard error shape.
app.MapFallback(() => Errors.NotFound("Route not found"));

// The PORT env variable wins over everything else (ASPNETCORE_URLS,
// launchSettings.json) - passing the URL here overrides any configured address.
app.Run($"http://0.0.0.0:{port}");
