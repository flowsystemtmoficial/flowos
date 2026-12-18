using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <summary>Parte da API usada pelo motor de sync offline (permite testar sem rede).</summary>
public interface IGrillSyncApi
{
    Task<object?> SyncPushAsync(object args, CancellationToken ct = default);
    Task<object?> SyncPullAsync(object args, CancellationToken ct = default);
    Task<List<GrillTable>> GetTablesAsync(CancellationToken ct = default);
    Task<List<GrillOrder>> GetActiveOrdersAsync(CancellationToken ct = default);
    Task<List<MenuItem>> GetMenuItemsAsync(
        string? categoria = null,
        bool includeInactive = false,
        CancellationToken ct = default);
}
