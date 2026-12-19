using System.Text.Json;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class MenuOptionsTests
{
    private static ChosenOption Variation(string nome, decimal preco) =>
        new() { Grupo = "Variações", Nome = nome, Preco = preco, Tipo = OptionGroup.VariationType };

    private static ChosenOption Addon(string nome, decimal preco = 0) =>
        new() { Grupo = "Adicionais", Nome = nome, Preco = preco, Tipo = OptionGroup.AddonType };

    [Fact]
    public void Variation_price_replaces_base_and_addons_add()
    {
        var price = MenuOptionRules.UnitPrice(10m, [Variation("700ml", 16m), Addon("Morango"), Addon("Leite", 2.5m)]);
        Assert.Equal(18.5m, price);
    }

    [Fact]
    public void Variation_without_price_keeps_base_price()
    {
        Assert.Equal(12m, MenuOptionRules.UnitPrice(12m, [Variation("300ml", 0m)]));
        Assert.Equal(12m, MenuOptionRules.UnitPrice(12m, null));
    }

    [Fact]
    public void Summary_and_key_ignore_order_for_key_only()
    {
        var a = new[] { Addon("Banana"), Addon("Granola") };
        var b = new[] { Addon("Granola"), Addon("Banana") };
        Assert.Equal(MenuOptionRules.Key(a), MenuOptionRules.Key(b));
        Assert.Equal("Banana, Granola", MenuOptionRules.Summary(a));
    }

    [Fact]
    public void Kitchen_note_joins_options_and_observation()
    {
        Assert.Equal("700ml, Morango | sem leite", MenuOptionRules.KitchenNote([Variation("700ml", 16m), Addon("Morango")], " sem leite "));
        Assert.Null(MenuOptionRules.KitchenNote(null, "  "));
        Assert.Equal("sem cebola", MenuOptionRules.KitchenNote([], "sem cebola"));
    }

    [Fact]
    public void Validate_enforces_required_and_max()
    {
        var variacoes = new OptionGroup
        {
            Nome = "Variações", Tipo = OptionGroup.VariationType, Obrigatorio = true,
            Opcoes = [new OptionChoice { Nome = "300ml" }, new OptionChoice { Nome = "700ml" }],
        };
        var adicionais = new OptionGroup
        {
            Nome = "Adicionais", Tipo = OptionGroup.AddonType, Max = 3,
            Opcoes = [.. Enumerable.Range(1, 4).Select(i => new OptionChoice { Nome = $"o{i}" })],
        };
        OptionGroup[] groups = [variacoes, adicionais];

        Assert.NotNull(MenuOptionRules.Validate(groups, new Dictionary<string, int>()));
        Assert.Null(MenuOptionRules.Validate(groups, new Dictionary<string, int> { ["Variações"] = 1, ["Adicionais"] = 3 }));
        Assert.NotNull(MenuOptionRules.Validate(groups, new Dictionary<string, int> { ["Variações"] = 1, ["Adicionais"] = 4 }));
    }

    [Fact]
    public void Menu_item_reads_option_groups_from_server_json()
    {
        const string json = """
            {"_id":"1","nome":"Açaí","preco":"10.00","categoria":"Sobremesas",
             "optionGroups":[{"nome":"Variações","tipo":"variacao","obrigatorio":true,"min":1,"max":1,
               "opcoes":[{"nome":"300ml","preco":"10.00"},{"nome":"700ml","preco":16}]}]}
            """;
        var item = JsonSerializer.Deserialize<MenuItem>(json)!;
        Assert.True(item.HasOptions);
        Assert.True(item.OptionGroups[0].IsVariation);
        Assert.Equal(16m, item.OptionGroups[0].Opcoes[1].Preco);
        Assert.Equal(1, item.OptionGroups[0].EffectiveMin);
    }

    [Fact]
    public void Menu_item_without_groups_has_no_options()
    {
        var item = JsonSerializer.Deserialize<MenuItem>("""{"_id":"1","nome":"Coca","preco":5}""")!;
        Assert.False(item.HasOptions);
    }

    [Fact]
    public void Create_payload_carries_chosen_options_only_when_present()
    {
        var request = new DeliveryCreateRequest(
            DeliveryKind.Balcao,
            [
                new DeliveryLineInput("1", "Açaí", 18.5m, 2, "sem leite", [Variation("700ml", 16m), Addon("Leite", 2.5m)]),
                new DeliveryLineInput("2", "Coca", 5m, 1),
            ]);

        var json = JsonSerializer.Serialize(DeliveryPayloads.Create(request));
        using var doc = JsonDocument.Parse(json);
        var items = doc.RootElement.GetProperty("items");
        Assert.Equal(2, items[0].GetProperty("opcoes").GetArrayLength());
        Assert.Equal("700ml", items[0].GetProperty("opcoes")[0].GetProperty("nome").GetString());
        Assert.False(items[1].TryGetProperty("opcoes", out _));
        Assert.Equal(18.5m, items[0].GetProperty("preco").GetDecimal());
    }
}
