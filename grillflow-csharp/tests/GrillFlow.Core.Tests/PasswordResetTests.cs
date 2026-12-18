using System.Net;
using System.Text;
using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Config;
using GrillFlow.Core.Services;
using Microsoft.Extensions.Options;
using Xunit;

namespace GrillFlow.Core.Tests;

public class PasswordResetTests
{
    private sealed class FakeHandler : HttpMessageHandler
    {
        private readonly HttpStatusCode _status;
        private readonly string _body;

        public FakeHandler(HttpStatusCode status, string body)
        {
            _status = status;
            _body = body;
        }

        public string? LastPath { get; private set; }
        public string? LastBody { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            LastPath = request.RequestUri?.AbsolutePath;
            LastBody = request.Content == null ? null : await request.Content.ReadAsStringAsync(ct);
            return new HttpResponseMessage(_status)
            {
                Content = new StringContent(_body, Encoding.UTF8, "application/json"),
            };
        }
    }

    private static (AuthService Auth, FakeHandler Handler) Create(HttpStatusCode status, string body)
    {
        var handler = new FakeHandler(status, body);
        var http = new HttpClient(handler);
        var client = new ConvexClient(http, Options.Create(new ApiOptions { BaseUrl = "https://api.example.test" }));
        return (new AuthService(client, new MemorySessionStore()), handler);
    }

    [Fact]
    public async Task RequestPasswordReset_PostsNormalizedEmail()
    {
        var (auth, handler) = Create(HttpStatusCode.OK, "{\"message\":\"ok\"}");

        await auth.RequestPasswordResetAsync("  Fulano@Exemplo.COM ");

        Assert.Equal("/auth/forgot-password", handler.LastPath);
        using var doc = JsonDocument.Parse(handler.LastBody!);
        Assert.Equal("fulano@exemplo.com", doc.RootElement.GetProperty("email").GetString());
    }

    [Fact]
    public async Task ResetPassword_PostsEmailCodeAndNewPassword()
    {
        var (auth, handler) = Create(HttpStatusCode.OK, "{\"message\":\"ok\"}");

        await auth.ResetPasswordAsync("fulano@exemplo.com", " 123456 ", "novaSenha1");

        Assert.Equal("/auth/reset-password", handler.LastPath);
        using var doc = JsonDocument.Parse(handler.LastBody!);
        Assert.Equal("fulano@exemplo.com", doc.RootElement.GetProperty("email").GetString());
        Assert.Equal("123456", doc.RootElement.GetProperty("code").GetString());
        Assert.Equal("novaSenha1", doc.RootElement.GetProperty("newPassword").GetString());
    }

    [Fact]
    public async Task ResetPassword_ServerError_Throws()
    {
        var (auth, _) = Create(HttpStatusCode.BadRequest, "{\"error\":\"Código de verificação inválido.\"}");

        await Assert.ThrowsAsync<ConvexApiException>(() =>
            auth.ResetPasswordAsync("fulano@exemplo.com", "000000", "novaSenha1"));
    }
}
