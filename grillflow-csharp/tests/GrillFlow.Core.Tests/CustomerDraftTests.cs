using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class CustomerDraftTests
{
    private static CustomerDraft Valid() => new("Ana", "(51) 45484-9454", Street: "Rua das Flores",
        Number: "120", Neighborhood: "Centro", City: "Canoas");

    [Fact]
    public void Cadastro_completo_e_valido() => Assert.Null(Valid().Validate());

    [Theory]
    [InlineData("", "51 99999-0000", "Rua", "1", "Centro", "Cidade")]
    [InlineData("Ana", "123", "Rua", "1", "Centro", "Cidade")]
    [InlineData("Ana", "51 99999-0000", "", "1", "Centro", "Cidade")]
    [InlineData("Ana", "51 99999-0000", "Rua", "", "Centro", "Cidade")]
    [InlineData("Ana", "51 99999-0000", "Rua", "1", "", "Cidade")]
    [InlineData("Ana", "51 99999-0000", "Rua", "1", "Centro", "")]
    public void Campos_obrigatorios_sao_exigidos(string name, string phone, string street, string number, string hood, string city) =>
        Assert.NotNull(new CustomerDraft(name, phone, Street: street, Number: number, Neighborhood: hood, City: city).Validate());

    [Fact]
    public void Email_sem_arroba_e_recusado() =>
        Assert.NotNull((Valid() with { Email = "ana.com" }).Validate());

    [Fact]
    public void Endereco_e_composto_sem_partes_vazias()
    {
        Assert.Equal("Rua das Flores, 120 - Centro - Canoas", Valid().ComposeAddress());
        Assert.Equal("Rua das Flores, 120 - apto 3 - Centro - Canoas", (Valid() with { Complement = " apto 3 " }).ComposeAddress());
    }

    [Fact]
    public void Notas_guardam_documento_e_referencia()
    {
        Assert.Null(Valid().ComposeNotes());
        var notes = (Valid() with { Document = "123", Reference = "Perto da praça" }).ComposeNotes();
        Assert.Equal("CPF/CNPJ: 123\nReferência: Perto da praça", notes);
    }

    [Fact]
    public void Payload_usa_os_campos_do_servidor()
    {
        var p = Valid().ToPayload();
        Assert.Equal("Ana", p["name"]);
        Assert.Equal("(51) 45484-9454", p["phone"]);
        Assert.Null(p["email"]);
        Assert.Equal("Rua das Flores, 120 - Centro - Canoas", p["address"]);
    }
}
