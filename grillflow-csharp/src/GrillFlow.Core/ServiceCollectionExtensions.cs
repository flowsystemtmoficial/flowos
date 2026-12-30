using GrillFlow.Core.Api;
using GrillFlow.Core.Config;
using GrillFlow.Core.Services;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace GrillFlow.Core;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddGrillFlowCore(this IServiceCollection services)
    {
        // ConvexClient DEVE ser singleton: AddHttpClient<T> seria transient e
        // AuthService / GrillApiService ficariam com instâncias diferentes (token perdido).
        services.AddHttpClient("GrillFlow.Api");
        services.AddSingleton<ConvexClient>(sp =>
        {
            var http = sp.GetRequiredService<IHttpClientFactory>().CreateClient("GrillFlow.Api");
            return new ConvexClient(http, sp.GetRequiredService<IOptions<ApiOptions>>());
        });
        services.AddSingleton<ISessionStore, FileSessionStore>();
        services.AddSingleton<OfflineCredentialStore>();
        services.AddSingleton<AuthService>();
        services.AddSingleton<GrillApiService>();
        services.AddSingleton<IGrillSyncApi>(sp => sp.GetRequiredService<GrillApiService>());
        return services;
    }
}
