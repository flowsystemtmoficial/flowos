using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public class CustomerDraftTests
{
    private static CustomerAddress Flores() => new() { Street = "Rua das Flores", Number = "120", Neighborhood = "Centro", City = "Canoas" };

    private static CustomerDraft Valid() => new("Ana", "(51) 45484-9454", Addresses: [Flores()]);

    [Fact]
    public void Cadastro_completo_e_valido() => Assert.Null(Valid().Validate());

    [Theory]
    [InlineData("", "51 99999-0000")]
    [InlineData("Ana", "123")]
    public void Nome_e_telefone_sao_exigidos(string name, string phone) =>
        Assert.NotNull(new CustomerDraft(name, phone, Addresses: [Flores()]).Validate());

    [Fact]
    public void Sem_endereco_so_vale_quando_nao_exigido()
    {
        var draft = new CustomerDraft("Ana", "51 99999-0000");
        Assert.NotNull(draft.Validate());
        Assert.Null(draft.Validate(requireAddress: false));
    }

    [Theory]
    [InlineData("", "1", "Centro", "Cidade")]
    [InlineData("Rua", "", "Centro", "Cidade")]
    [InlineData("Rua", "1", "", "Cidade")]
    [InlineData("Rua", "1", "Centro", "")]
    public void Endereco_incompleto_e_recusado(string street, string number, string hood, string city)
    {
        var address = new CustomerAddress { Street = street, Number = number, Neighborhood = hood, City = city };
        Assert.NotNull(address.Validate());
        Assert.NotNull(new CustomerDraft("Ana", "51 99999-0000", Addresses: [address]).Validate());
    }

    [Fact]
    public void Email_sem_arroba_e_recusado() =>
        Assert.NotNull((Valid() with { Email = "ana.com" }).Validate());

    [Fact]
    public void Endereco_e_exibido_sem_partes_vazias()
    {
        Assert.Equal("Rua das Flores, 120 - Centro - Canoas", Flores().Display);
        var withComplement = Flores();
        withComplement.Complement = " apto 3 ";
        Assert.Equal("Rua das Flores, 120 - apto 3 - Centro - Canoas", withComplement.Display);
    }

    [Fact]
    public void Cliente_antigo_com_so_texto_vira_um_endereco()
    {
        var customer = new Customer { Name = "Bia", Address = "Rua Velha, 10 - Centro" };
        Assert.Single(customer.AllAddresses);
        Assert.Equal("Rua Velha, 10 - Centro", customer.AllAddresses[0].Display);
        Assert.Empty(new Customer { Name = "Sem endereço" }.AllAddresses);
    }

    [Fact]
    public void Lista_do_servidor_tem_prioridade_sobre_o_texto_antigo()
    {
        var customer = new Customer { Name = "Ana", Address = "velho", Addresses = [Flores(), new CustomerAddress { Street = "Av. B" }] };
        Assert.Equal(2, customer.AllAddresses.Count);
    }

    [Fact]
    public void Adicionar_e_remover_endereco_nao_altera_o_original()
    {
        var draft = Valid();
        var two = draft.WithAddress(new CustomerAddress { Street = "Av. B", Number = "5", Neighborhood = "X", City = "Y" });
        Assert.Single(draft.AddressList);
        Assert.Equal(2, two.AddressList.Count);
        Assert.Single(two.WithoutAddress(0).AddressList);
        Assert.Equal("Av. B", two.WithoutAddress(0).AddressList[0].Street);
    }

    [Fact]
    public void FromCustomer_leva_observacao_documento_e_enderecos()
    {
        var customer = new Customer { Name = "Ana", Phone = "51 9", Notes = "Muito molho!", Document = "123", Addresses = [Flores()] };
        var draft = CustomerDraft.FromCustomer(customer);
        Assert.Equal("Muito molho!", draft.Notes);
        Assert.Equal("123", draft.Document);
        Assert.Single(draft.AddressList);
    }

    [Fact]
    public void Payload_usa_os_campos_do_servidor()
    {
        var p = (Valid() with { Notes = " Muito molho! " }).ToPayload("c1");
        Assert.Equal("c1", p["id"]);
        Assert.Equal("Ana", p["name"]);
        Assert.Equal("Muito molho!", p["notes"]);
        Assert.Null(p["email"]);
        var list = Assert.IsType<List<Dictionary<string, object?>>>(p["addresses"]);
        Assert.Equal("Rua das Flores", list[0]["street"]);
        Assert.Null(list[0]["complement"]);
        Assert.False(Valid().ToPayload().ContainsKey("id"));
    }
}
