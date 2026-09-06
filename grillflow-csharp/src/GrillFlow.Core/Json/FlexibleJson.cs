using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace GrillFlow.Core.Json;

/// <summary>Aceita string ou número no JSON (ex.: user.id do Postgres).</summary>
public sealed class FlexibleStringConverter : JsonConverter<string?>
{
    public override string? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        reader.TokenType switch
        {
            JsonTokenType.String => reader.GetString(),
            JsonTokenType.Number => reader.TryGetInt64(out var l)
                ? l.ToString()
                : reader.GetDouble().ToString(CultureInfo.InvariantCulture),
            JsonTokenType.True => "true",
            JsonTokenType.False => "false",
            JsonTokenType.Null => null,
            _ => null,
        };

    public override void Write(Utf8JsonWriter writer, string? value, JsonSerializerOptions options)
    {
        if (value is null) writer.WriteNullValue();
        else writer.WriteStringValue(value);
    }
}

/// <summary>
/// Postgres NUMERIC via node-pg chega como string ("12.50"). Sem isso o cardápio/caixa
/// quebram na desserialização System.Text.Json.
/// </summary>
public sealed class FlexibleDecimalConverter : JsonConverter<decimal>
{
    public override decimal Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        reader.TokenType switch
        {
            JsonTokenType.Number => reader.GetDecimal(),
            JsonTokenType.String => Parse(reader.GetString()),
            JsonTokenType.Null => 0m,
            _ => 0m,
        };

    public override void Write(Utf8JsonWriter writer, decimal value, JsonSerializerOptions options) =>
        writer.WriteNumberValue(value);

    internal static decimal Parse(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return 0m;
        var text = raw.Trim().Replace(',', '.');
        return decimal.TryParse(text, NumberStyles.Any, CultureInfo.InvariantCulture, out var v) ? v : 0m;
    }
}

public sealed class FlexibleNullableDecimalConverter : JsonConverter<decimal?>
{
    public override decimal? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        reader.TokenType switch
        {
            JsonTokenType.Null => null,
            JsonTokenType.Number => reader.GetDecimal(),
            JsonTokenType.String => string.IsNullOrWhiteSpace(reader.GetString())
                ? null
                : FlexibleDecimalConverter.Parse(reader.GetString()),
            _ => null,
        };

    public override void Write(Utf8JsonWriter writer, decimal? value, JsonSerializerOptions options)
    {
        if (value is null) writer.WriteNullValue();
        else writer.WriteNumberValue(value.Value);
    }
}

public static class ApiErrorParser
{
    public static string ToUserMessage(string? raw, int? statusCode = null)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return statusCode switch
            {
                401 => "Usuário ou senha incorretos.",
                403 => "Sua conta não tem acesso a este aplicativo.",
                404 => "Serviço não encontrado. Verifique a conexão.",
                >= 500 => "Erro no servidor. Tente novamente em instantes.",
                _ => "Não foi possível concluir a operação.",
            };
        }

        var text = raw.Trim();

        // "HTTP 401: {...}"
        var jsonStart = text.IndexOf('{');
        if (jsonStart >= 0)
        {
            var json = text[jsonStart..];
            try
            {
                using var doc = JsonDocument.Parse(json);
                if (doc.RootElement.TryGetProperty("error", out var err))
                {
                    var msg = err.GetString();
                    if (!string.IsNullOrWhiteSpace(msg)) return msg!;
                }
                if (doc.RootElement.TryGetProperty("errorMessage", out var err2))
                {
                    var msg = err2.GetString();
                    if (!string.IsNullOrWhiteSpace(msg)) return msg!;
                }
                if (doc.RootElement.TryGetProperty("message", out var err3))
                {
                    var msg = err3.GetString();
                    if (!string.IsNullOrWhiteSpace(msg)) return msg!;
                }
            }
            catch
            {
                // fall through
            }
        }

        if (text.Contains("incorretos", StringComparison.OrdinalIgnoreCase))
            return "Usuário ou senha incorretos.";
        if (text.Contains("ROLE_NOT_ALLOWED", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("não tem acesso", StringComparison.OrdinalIgnoreCase))
            return "Sua conta não tem acesso a este aplicativo.";
        if (text.Contains("JSON value could not be converted", StringComparison.OrdinalIgnoreCase))
            return "Resposta inválida do servidor. Atualize o aplicativo.";
        if (text.Contains("Failed to fetch", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("HttpRequestException", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("connection", StringComparison.OrdinalIgnoreCase))
            return "Sem conexão com o servidor. Verifique a internet.";

        if (text.StartsWith("HTTP ", StringComparison.OrdinalIgnoreCase) && text.Length > 20)
            return statusCode == 401 ? "Usuário ou senha incorretos." : "Não foi possível autenticar. Tente novamente.";

        return text.Length > 180 ? text[..180] + "…" : text;
    }
}
