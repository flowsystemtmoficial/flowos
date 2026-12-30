using GrillFlow.Core.Api;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class OfflineCredentialStoreTests : IDisposable
{
    private readonly string _path = Path.Combine(Path.GetTempPath(), $"grill-pin-{Guid.NewGuid():N}.bin");
    private DateTimeOffset _now = new(2026, 1, 1, 12, 0, 0, TimeSpan.Zero);

    public void Dispose()
    {
        if (File.Exists(_path)) File.Delete(_path);
    }

    private OfflineCredentialStore Store() => new(_path, () => _now);

    private static MemorySessionStore Session()
    {
        var session = new MemorySessionStore();
        session.SetSession(new LoginResponse
        {
            Token = "t",
            RefreshToken = "r",
            User = new AuthUserDto { Id = "1", Email = "ana@loja.com", Role = "grill_caixa" },
        });
        return session;
    }

    [Fact]
    public void Pin_Entra_E_Sobrevive_Ao_Login_Com_Senha()
    {
        var store = Store();
        store.Remember("ana", "senha123", Session());
        store.SetPin(Session(), "1234");
        store.Remember("ana@loja.com", "senha123", Session());

        var op = Assert.Single(store.ListOperators());
        Assert.Equal("t", store.VerifyPin(op.Login, "1234")?.Response.Token);
    }

    [Fact]
    public void Cinco_Pins_Errados_Apagam_O_Pin_Mas_Nao_A_Senha()
    {
        var store = Store();
        store.Remember("ana", "senha123", Session());
        store.SetPin(Session(), "1234");

        for (var i = 0; i < 4; i++)
            Assert.Equal(401, Assert.Throws<ConvexApiException>(() => store.VerifyPin("ana", "0000")).StatusCode);
        Assert.Equal(403, Assert.Throws<ConvexApiException>(() => store.VerifyPin("ana", "0000")).StatusCode);

        Assert.Empty(store.ListOperators());
        Assert.NotNull(store.Verify("ana", "senha123"));
    }

    [Fact]
    public void Pin_Vence_Depois_De_30_Dias_Sem_Servidor()
    {
        var store = Store();
        store.SetPin(Session(), "1234");
        _now = _now.AddDays(31);

        Assert.Null(store.VerifyPin("ana@loja.com", "1234"));
    }
}
