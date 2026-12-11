using System.Net;
using System.Net.Sockets;
using GrillFlow.Core.Api;

namespace GrillFlow.Offline;

public static class NetworkErrors
{
    public static bool IsTransient(Exception ex)
    {
        for (var e = ex; e != null; e = e.InnerException!)
        {
            if (e is SocketException)
                return true;

            if (e is HttpRequestException http)
            {
                // 4xx (exceto timeout/rate-limit) = erro de cliente/negócio, não fila offline
                if (http.StatusCode is >= HttpStatusCode.BadRequest and < HttpStatusCode.InternalServerError
                    && http.StatusCode is not HttpStatusCode.RequestTimeout
                    && (int)http.StatusCode != 429)
                {
                    return false;
                }
                return true;
            }

            if (e is TimeoutException)
                return true;

            if (e is TaskCanceledException or OperationCanceledException)
                return true;

            if (e is ConvexApiException api)
            {
                // 502/503/504/408/429 = gateway/indisponível — ok enfileirar
                // 500 NÃO: o emulador Convex devolve 500 em erro de negócio (caixa fechado etc.)
                if (api.StatusCode is 408 or 429 or 502 or 503 or 504)
                    return true;
                if (api.StatusCode is >= 400 and < 600)
                    return false;
                return ContainsNetworkHint(api.Message);
            }

            if (ContainsNetworkHint(e.Message))
                return true;
        }
        return false;
    }

    private static bool ContainsNetworkHint(string? message)
    {
        if (string.IsNullOrWhiteSpace(message)) return false;
        return message.Contains("timed out", StringComparison.OrdinalIgnoreCase)
               || message.Contains("timeout", StringComparison.OrdinalIgnoreCase)
               || message.Contains("Unable to connect", StringComparison.OrdinalIgnoreCase)
               || message.Contains("No such host", StringComparison.OrdinalIgnoreCase)
               || message.Contains("Connection refused", StringComparison.OrdinalIgnoreCase)
               || message.Contains("actively refused", StringComparison.OrdinalIgnoreCase)
               || message.Contains("Failed to fetch", StringComparison.OrdinalIgnoreCase)
               || message.Contains("nome conhecido", StringComparison.OrdinalIgnoreCase)
               || message.Contains("network is unreachable", StringComparison.OrdinalIgnoreCase)
               || message.Contains("falha na conex", StringComparison.OrdinalIgnoreCase)
               || message.Contains("sem conex", StringComparison.OrdinalIgnoreCase)
               || message.Contains("host desconhecido", StringComparison.OrdinalIgnoreCase);
    }
}
