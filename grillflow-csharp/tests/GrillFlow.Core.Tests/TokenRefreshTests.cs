using System.Net;
using System.Text;
using GrillFlow.Core.Api;
using GrillFlow.Core.Config;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Microsoft.Extensions.Options;
using Xunit;

namespace GrillFlow.Core.Tests;

public class TokenRefreshTests
{
    private sealed class FakeHandler : HttpMessageHandler
    {
        public readonly List<(string Path, string? Auth)> Calls = new();
        public Func<HttpRequestMessage, HttpResponseMessage> Respond { get; set; } = _ => new(HttpStatusCode.OK);

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            Calls.Add((request.RequestUri!.AbsolutePath, request.Headers.Authorization?.Parameter));
            return Task.FromResult(Respond(request));
        }
    }

    private static HttpResponseMessage Json(HttpStatusCode code, string body) =>
        new(code) { Content = new StringContent(body, Encoding.UTF8, "application/json") };

    private static (ConvexClient Client, AuthService Auth, MemorySessionStore Store, FakeHandler Handler) Build(
        Func<HttpRequestMessage, HttpResponseMessage> respond)
    {
        AppLog.Configure(Path.Combine(Path.GetTempPath(), "grill-test-logs"));
        var handler = new FakeHandler { Respond = respond };
        var http = new HttpClient(handler);
        var client = new ConvexClient(http, Options.Create(new ApiOptions { BaseUrl = "https://example.test", Flavor = "grillflow" }));
        var store = new MemorySessionStore();
        store.SetSession(new LoginResponse
        {
            Token = "old",
            RefreshToken = "r1",
            User = new AuthUserDto { Email = "a@b.com", Role = "grill_caixa" },
        });
        var auth = new AuthService(client, store);
        return (client, auth, store, handler);
    }

    private const string Ok = "{\"status\":\"success\",\"value\":{\"n\":1}}";

    [Fact]
    public async Task Expired_Token_Is_Refreshed_And_Request_Retried()
    {
        var (client, _, store, handler) = Build(req =>
        {
            var path = req.RequestUri!.AbsolutePath;
            if (path == "/auth/refresh")
                return Json(HttpStatusCode.OK, "{\"token\":\"new\",\"refreshToken\":\"r2\"}");
            return req.Headers.Authorization?.Parameter == "new"
                ? Json(HttpStatusCode.OK, Ok)
                : Json(HttpStatusCode.Unauthorized, "{\"error\":\"expirado\"}");
        });
        var unauthorized = 0;
        client.Unauthorized += () => unauthorized++;

        var result = await client.QueryAsync<Dictionary<string, int>>("grill:getTables");

        Assert.Equal(1, result!["n"]);
        Assert.Equal(0, unauthorized);
        Assert.Equal("new", store.Token);
        Assert.Equal("r2", store.RefreshToken);
        Assert.Equal("a@b.com", store.User!.Email); // usuário preservado
        Assert.Equal(3, handler.Calls.Count);
    }

    [Fact]
    public async Task Rejected_Refresh_Clears_Session()
    {
        var (client, _, store, _) = Build(req =>
            req.RequestUri!.AbsolutePath == "/auth/refresh"
                ? Json(HttpStatusCode.Unauthorized, "{\"error\":\"Refresh token inválido.\"}")
                : Json(HttpStatusCode.Unauthorized, "{\"error\":\"expirado\"}"));

        var ex = await Assert.ThrowsAsync<ConvexApiException>(() => client.QueryAsync<object>("grill:getTables"));

        Assert.Equal(401, ex.StatusCode);
        Assert.False(store.IsAuthenticated);
    }

    [Fact]
    public async Task Refresh_Without_Network_Keeps_Session()
    {
        var (client, _, store, _) = Build(req =>
        {
            if (req.RequestUri!.AbsolutePath == "/auth/refresh")
                throw new HttpRequestException("sem rede");
            return Json(HttpStatusCode.Unauthorized, "{\"error\":\"expirado\"}");
        });

        await Assert.ThrowsAsync<ConvexApiException>(() => client.QueryAsync<object>("grill:getTables"));

        Assert.True(store.IsAuthenticated);
        Assert.Equal("r1", store.RefreshToken);
    }

    [Fact]
    public async Task Auth_Error_In_200_Body_Also_Triggers_Refresh()
    {
        var (client, _, store, _) = Build(req =>
        {
            if (req.RequestUri!.AbsolutePath == "/auth/refresh")
                return Json(HttpStatusCode.OK, "{\"token\":\"new\"}");
            return req.Headers.Authorization?.Parameter == "new"
                ? Json(HttpStatusCode.OK, Ok)
                : Json(HttpStatusCode.OK, "{\"status\":\"error\",\"errorMessage\":\"Não autenticado\"}");
        });

        var result = await client.QueryAsync<Dictionary<string, int>>("grill:getTables");

        Assert.Equal(1, result!["n"]);
        Assert.Equal("new", store.Token);
        Assert.Equal("r1", store.RefreshToken); // servidor não mandou novo: mantém o anterior
    }

    [Fact]
    public async Task Auth_Error_In_500_Body_Also_Triggers_Refresh()
    {
        var (client, _, store, _) = Build(req =>
        {
            if (req.RequestUri!.AbsolutePath == "/auth/refresh")
                return Json(HttpStatusCode.OK, "{\"token\":\"new\",\"refreshToken\":\"r2\"}");
            return req.Headers.Authorization?.Parameter == "new"
                ? Json(HttpStatusCode.OK, Ok)
                : Json(HttpStatusCode.InternalServerError,
                    "{\"status\":\"error\",\"errorMessage\":\"Não autenticado ou organização não associada.\"}");
        });

        var result = await client.QueryAsync<Dictionary<string, int>>("grill:getTables");

        Assert.Equal(1, result!["n"]);
        Assert.Equal("new", store.Token);
    }

    [Fact]
    public async Task Auth_Error_In_500_Body_With_Rejected_Refresh_Clears_Session()
    {
        var (client, _, store, _) = Build(req =>
            req.RequestUri!.AbsolutePath == "/auth/refresh"
                ? Json(HttpStatusCode.Unauthorized, "{\"error\":\"Refresh token inválido.\"}")
                : Json(HttpStatusCode.InternalServerError,
                    "{\"status\":\"error\",\"errorMessage\":\"Não autenticado ou organização não associada.\"}"));

        var ex = await Assert.ThrowsAsync<ConvexApiException>(() => client.QueryAsync<object>("grill:getTables"));

        Assert.Equal(401, ex.StatusCode);
        Assert.False(store.IsAuthenticated);
    }

    [Fact]
    public async Task Wrong_Password_On_Login_Does_Not_Trigger_Refresh()
    {
        var (_, auth, store, handler) = Build(_ => Json(HttpStatusCode.Unauthorized, "{\"error\":\"Credenciais inválidas\"}"));

        await Assert.ThrowsAsync<ConvexApiException>(() => auth.LoginAsync("x", "y"));

        Assert.DoesNotContain(handler.Calls, c => c.Path == "/auth/refresh");
        Assert.True(store.IsAuthenticated); // sessão anterior intacta
    }
}
