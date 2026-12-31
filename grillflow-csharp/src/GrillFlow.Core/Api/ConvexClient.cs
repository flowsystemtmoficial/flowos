using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using GrillFlow.Core.Config;
using GrillFlow.Core.Logging;
using Microsoft.Extensions.Options;

namespace GrillFlow.Core.Api;

public sealed class ConvexClient
{
    private static readonly JsonSerializerOptions JsonOptions = CreateJsonOptions();

    public static JsonSerializerOptions CreateJsonOptions()
    {
        var options = new JsonSerializerOptions
        {
            PropertyNameCaseInsensitive = true,
            PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
            NumberHandling = System.Text.Json.Serialization.JsonNumberHandling.AllowReadingFromString,
        };
        options.Converters.Add(new GrillFlow.Core.Json.FlexibleDecimalConverter());
        options.Converters.Add(new GrillFlow.Core.Json.FlexibleNullableDecimalConverter());
        options.Converters.Add(new GrillFlow.Core.Json.FlexibleIntConverter());
        options.Converters.Add(new GrillFlow.Core.Json.FlexibleNullableIntConverter());
        options.Converters.Add(new GrillFlow.Core.Json.PrintJobPayloadConverter());
        return options;
    }

    private readonly HttpClient _http;
    private readonly ApiOptions _options;
    private string? _token;
    private string? _orgSlug;
    private Func<string?>? _tokenProvider;
    private Func<CancellationToken, Task<bool?>>? _refreshHandler;
    private readonly SemaphoreSlim _refreshGate = new(1, 1);
    private string? _unrenewableToken;
    private string? _rejectedToken;

    public event Action? Unauthorized;

    private static readonly AsyncLocal<string?> CurrentMutationId = new();

    /// <summary>
    /// As mutations feitas dentro do escopo vão com este id: se a resposta se perder e a operação
    /// for para a fila, o servidor reconhece a repetição.
    /// </summary>
    public static IDisposable UseMutationId(string id)
    {
        var previous = CurrentMutationId.Value;
        CurrentMutationId.Value = id;
        return new Scope(() => CurrentMutationId.Value = previous);
    }

    private sealed class Scope(Action onDispose) : IDisposable
    {
        public void Dispose() => onDispose();
    }

    public ConvexClient(HttpClient http, IOptions<ApiOptions> options)
    {
        _http = http;
        _options = options.Value;
        _http.BaseAddress = new Uri(NormalizeUrl(_options.BaseUrl).TrimEnd('/') + "/");
        _orgSlug = string.IsNullOrWhiteSpace(_options.OrgSlug) ? null : _options.OrgSlug;
    }

    public void SetTokenProvider(Func<string?> provider) => _tokenProvider = provider;

    public void SetAuth(string? token) => _token = token;

    public void SetOrgSlug(string? orgSlug) =>
        _orgSlug = string.IsNullOrWhiteSpace(orgSlug) || orgSlug == "grillflow" ? null : orgSlug;

    public Task<T?> QueryAsync<T>(string path, object? args = null, CancellationToken ct = default) =>
        SendAsync<T>("/api/query", path, args, ct);

    public Task<T?> MutationAsync<T>(string path, object? args = null, CancellationToken ct = default) =>
        SendAsync<T>("/api/mutation", path, args, ct);

    public Task MutationAsync(string path, object? args = null, CancellationToken ct = default) =>
        SendAsync<object>("/api/mutation", path, args, ct);

    public Task<T?> ActionAsync<T>(string path, object? args = null, CancellationToken ct = default) =>
        SendAsync<T>("/api/action", path, args, ct);

    /// <summary>
    /// Chamado quando uma requisição autenticada volta 401. Retorna true se renovou o token
    /// (a requisição é repetida uma vez), false se o servidor recusou a renovação (sessão
    /// inválida) e null se não deu para saber (ex.: sem rede) — nesse caso a sessão é mantida.
    /// </summary>
    public void SetRefreshHandler(Func<CancellationToken, Task<bool?>> handler) => _refreshHandler = handler;

    public async Task<T?> GetJsonAsync<T>(string relativeUrl, CancellationToken ct = default)
    {
        var (code, payload) = await SendRawAsync(HttpMethod.Get, relativeUrl, null, ct).ConfigureAwait(false);
        return ParseJson<T>(code, payload);
    }

    public async Task<T?> PostJsonAsync<T>(string relativeUrl, object body, CancellationToken ct = default)
    {
        var (code, payload) = await SendRawAsync(HttpMethod.Post, relativeUrl, body, ct).ConfigureAwait(false);
        return ParseJson<T>(code, payload);
    }

    /// <summary>POST dos bytes na URL de upload (auth:generateUploadUrl); devolve a URL pública do arquivo.</summary>
    public async Task<string> UploadFileAsync(string uploadUrl, byte[] bytes, string contentType, CancellationToken ct = default)
    {
        using var content = new ByteArrayContent(bytes);
        content.Headers.ContentType = new System.Net.Http.Headers.MediaTypeHeaderValue(contentType);
        using var response = await _http.PostAsync(uploadUrl, content, ct).ConfigureAwait(false);
        var payload = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
        var id = ParseJson<Dictionary<string, string>>((int)response.StatusCode, payload)?.GetValueOrDefault("storageId");
        if (string.IsNullOrWhiteSpace(id))
            throw new ConvexApiException("O servidor não recebeu a foto.", (int)response.StatusCode);
        return uploadUrl.Replace("/api/convex_upload", "") + "/uploads/" + id;
    }

    private static T? ParseJson<T>(int code, string payload)
    {
        if (code is < 200 or >= 300)
        {
            var detail = TryReadConvexError(payload)
                         ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, code);
            throw new ConvexApiException(detail, code);
        }
        try
        {
            return JsonSerializer.Deserialize<T>(payload, JsonOptions);
        }
        catch (JsonException ex)
        {
            throw new ConvexApiException(
                GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message),
                code);
        }
    }

    private async Task<(int Code, string Payload)> SendRawAsync(
        HttpMethod method, string url, object? body, CancellationToken ct)
    {
        using var request = new HttpRequestMessage(method, url.TrimStart('/'));
        ApplyHeaders(request);
        if (CurrentMutationId.Value is { } mutationId && url.EndsWith("api/mutation", StringComparison.Ordinal))
            request.Headers.TryAddWithoutValidation("X-Client-Mutation-Id", mutationId);
        if (body != null)
        {
            request.Content = new StringContent(
                JsonSerializer.Serialize(body, JsonOptions), Encoding.UTF8, "application/json");
        }
        using var response = await _http.SendAsync(request, ct).ConfigureAwait(false);
        var payload = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
        return ((int)response.StatusCode, payload);
    }

    private async Task<T?> SendAsync<T>(string endpoint, string path, object? args, CancellationToken ct)
    {
        var body = new Dictionary<string, object?>
        {
            ["path"] = path,
            ["args"] = args ?? new { },
            ["format"] = "json",
        };

        for (var attempt = 0; ; attempt++)
        {
            var tokenUsed = CurrentToken();
            var (code, payload) = await SendRawAsync(HttpMethod.Post, endpoint, body, ct).ConfigureAwait(false);

            // O servidor às vezes devolve "Não autenticado..." com 500 (Error sem statusCode),
            // então o erro de auth é reconhecido pelo corpo em qualquer status.
            if (code == 401 || IsAuthErrorBody(payload))
            {
                var message = TryReadConvexError(payload)
                              ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, 401);

                if (attempt == 0 && _refreshHandler != null)
                {
                    var refreshed = await TryRefreshAsync(tokenUsed, ct).ConfigureAwait(false);
                    if (refreshed == true)
                    {
                        AppLog.Info("Auth", $"Token renovado; repetindo {path}");
                        continue;
                    }
                    if (refreshed == null)
                    {
                        // Não deu para renovar (rede). Mantém a sessão: o offline continua válido.
                        AppLog.Warn("Auth", $"401 em {path} e renovação indeterminada; sessão mantida");
                        throw new ConvexApiException(message, 401);
                    }
                }

                EndSession(tokenUsed, path);
                throw new ConvexApiException(message, 401);
            }

            if (code is < 200 or >= 300)
            {
                var detail = TryReadConvexError(payload)
                             ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, code);
                throw new ConvexApiException(detail, code);
            }

            using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(payload) ? "{}" : payload);
            var root = doc.RootElement;
            if (root.TryGetProperty("status", out var status) &&
                status.GetString() == "success")
            {
                if (!root.TryGetProperty("value", out var value) || value.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
                {
                    return default;
                }
                return value.Deserialize<T>(JsonOptions);
            }

            var error = root.TryGetProperty("errorMessage", out var err)
                ? err.GetString()
                : "Erro desconhecido do Convex";
            throw new ConvexApiException(error ?? "Erro desconhecido do Convex", code);
        }
    }

    private async Task<bool?> TryRefreshAsync(string? tokenUsed, CancellationToken ct)
    {
        var handler = _refreshHandler;
        if (handler == null) return false;

        // Uma renovação por vez: requisições concorrentes com 401 esperam e reaproveitam o token novo
        // (o refresh token é rotacionado no servidor, então dois refreshes simultâneos invalidariam um ao outro).
        await _refreshGate.WaitAsync(ct).ConfigureAwait(false);
        try
        {
            var current = CurrentToken();
            if (!string.IsNullOrWhiteSpace(current) && current != tokenUsed)
                return true;
            // Sem sessão ou renovação já recusada para este token: não insiste.
            if (string.IsNullOrWhiteSpace(current) || current == _unrenewableToken)
                return false;
            var refreshed = await handler(ct).ConfigureAwait(false);
            if (refreshed == false) _unrenewableToken = current;
            return refreshed;
        }
        finally
        {
            _refreshGate.Release();
        }
    }

    /// <summary>
    /// Avisa uma única vez por sessão. Respostas atrasadas de uma sessão já encerrada ou substituída
    /// (e chamadas sem sessão) não contam, para não repetir o aviso nem derrubar um login novo.
    /// </summary>
    private void EndSession(string? tokenUsed, string path)
    {
        if (string.IsNullOrWhiteSpace(tokenUsed) || tokenUsed != CurrentToken()) return;
        if (Interlocked.Exchange(ref _rejectedToken, tokenUsed) == tokenUsed) return;

        AppLog.Warn("Auth", $"Sessão recusada em {path}; encerrando sessão");
        Unauthorized?.Invoke();
    }

    // Com provider, a sessão é a única fonte: depois de limpa, o token antigo não é reenviado.
    private string? CurrentToken() => _tokenProvider != null ? _tokenProvider() : _token;

    private static bool IsAuthErrorBody(string payload)
    {
        if (string.IsNullOrWhiteSpace(payload)) return false;
        try
        {
            using var doc = JsonDocument.Parse(payload);
            var root = doc.RootElement;
            if (root.ValueKind != JsonValueKind.Object) return false;
            if (root.TryGetProperty("status", out var st) && st.GetString() == "success") return false;
            return root.TryGetProperty("errorMessage", out var err) && ContainsUnauthorized(err.GetString());
        }
        catch (JsonException)
        {
            return false;
        }
    }

    private void ApplyHeaders(HttpRequestMessage request)
    {
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.TryAddWithoutValidation("X-App-Flavor", _options.Flavor);
        var token = CurrentToken();
        if (!string.IsNullOrWhiteSpace(token))
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }
        if (!string.IsNullOrWhiteSpace(_orgSlug))
        {
            request.Headers.TryAddWithoutValidation("X-Org-Slug", _orgSlug);
        }
    }

    private static string? TryReadConvexError(string payload)
    {
        if (string.IsNullOrWhiteSpace(payload)) return null;
        try
        {
            using var doc = JsonDocument.Parse(payload);
            if (doc.RootElement.TryGetProperty("errorMessage", out var err))
            {
                var msg = err.GetString();
                if (!string.IsNullOrWhiteSpace(msg)) return msg;
            }
            if (doc.RootElement.TryGetProperty("error", out var err2))
            {
                var msg = err2.GetString();
                if (!string.IsNullOrWhiteSpace(msg)) return msg;
            }
        }
        catch (JsonException)
        {
            // corpo não é JSON — sem mensagem estruturada
        }
        return null;
    }

    private static bool ContainsUnauthorized(string? message) =>
        !string.IsNullOrWhiteSpace(message) &&
        (message.Contains("Não autenticado", StringComparison.OrdinalIgnoreCase) ||
         message.Contains("Nao autenticado", StringComparison.OrdinalIgnoreCase) ||
         message.Contains("Unauthorized", StringComparison.OrdinalIgnoreCase));

    private static string NormalizeUrl(string baseUrl)
    {
        var normalized = baseUrl.Trim().TrimEnd('/');
        if (normalized.StartsWith("http://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase))
        {
            return "https://" + normalized["http://".Length..];
        }
        return normalized;
    }
}

public sealed class ConvexApiException : Exception
{
    public int StatusCode { get; }

    public ConvexApiException(string message, int statusCode) : base(message)
    {
        StatusCode = statusCode;
    }
}
