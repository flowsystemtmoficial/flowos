using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using GrillFlow.Core.Config;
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

    public event Action? Unauthorized;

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

    public async Task<T?> GetJsonAsync<T>(string relativeUrl, CancellationToken ct = default)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, relativeUrl.TrimStart('/'));
        ApplyHeaders(request);
        using var response = await _http.SendAsync(request, ct).ConfigureAwait(false);
        var payload = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
        if (!response.IsSuccessStatusCode)
        {
            var detail = TryReadConvexError(payload)
                         ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, (int)response.StatusCode);
            throw new ConvexApiException(detail, (int)response.StatusCode);
        }
        try
        {
            return JsonSerializer.Deserialize<T>(payload, JsonOptions);
        }
        catch (JsonException ex)
        {
            throw new ConvexApiException(
                GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message),
                (int)response.StatusCode);
        }
    }

    public async Task<T?> PostJsonAsync<T>(string relativeUrl, object body, CancellationToken ct = default)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, relativeUrl.TrimStart('/'));
        ApplyHeaders(request);
        request.Content = new StringContent(JsonSerializer.Serialize(body, JsonOptions), Encoding.UTF8, "application/json");
        using var response = await _http.SendAsync(request, ct).ConfigureAwait(false);
        var payload = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
        if (!response.IsSuccessStatusCode)
        {
            var detail = TryReadConvexError(payload)
                         ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, (int)response.StatusCode);
            throw new ConvexApiException(detail, (int)response.StatusCode);
        }
        try
        {
            return JsonSerializer.Deserialize<T>(payload, JsonOptions);
        }
        catch (JsonException ex)
        {
            throw new ConvexApiException(
                GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message),
                (int)response.StatusCode);
        }
    }

    private async Task<T?> SendAsync<T>(string endpoint, string path, object? args, CancellationToken ct)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, endpoint.TrimStart('/'));
        ApplyHeaders(request);
        var body = new Dictionary<string, object?>
        {
            ["path"] = path,
            ["args"] = args ?? new { },
            ["format"] = "json",
        };
        request.Content = new StringContent(JsonSerializer.Serialize(body, JsonOptions), Encoding.UTF8, "application/json");

        using var response = await _http.SendAsync(request, ct).ConfigureAwait(false);
        var payload = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);

        if ((int)response.StatusCode == 401)
        {
            Unauthorized?.Invoke();
            throw new ConvexApiException(
                TryReadConvexError(payload)
                ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, 401),
                401);
        }

        if (!response.IsSuccessStatusCode)
        {
            var detail = TryReadConvexError(payload)
                         ?? GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(payload, (int)response.StatusCode);
            throw new ConvexApiException(detail, (int)response.StatusCode);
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
        if (ContainsUnauthorized(error))
        {
            Unauthorized?.Invoke();
        }
        throw new ConvexApiException(error ?? "Erro desconhecido do Convex", (int)response.StatusCode);
    }

    private void ApplyHeaders(HttpRequestMessage request)
    {
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.TryAddWithoutValidation("X-App-Flavor", _options.Flavor);
        var token = _tokenProvider?.Invoke() ?? _token;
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
        catch
        {
            // ignore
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
