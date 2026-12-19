using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public class RecipeListTests
{
    private static readonly List<RecipeProduct> Sample =
    [
        new() { Name = "Pizza", Category = "Carnes", IngredientCount = 2, StockControlled = true, Stock = -109, Suppliers = ["Veiga Soares"] },
        new() { Name = "Burguer", Category = "Lanches", IngredientCount = 1, StockControlled = true, Stock = 5, Suppliers = ["Atacadão", "Veiga Soares"] },
        new() { Name = "Pastel carne", Category = "Lanches" },
    ];

    [Fact]
    public void Filtra_por_descricao_grupo_fornecedor_e_controle()
    {
        Assert.Single(RecipeListRules.Filter(Sample, "pizz", null, null, null));
        Assert.Equal(2, RecipeListRules.Filter(Sample, null, "Lanches", null, null).Count);
        Assert.Equal(2, RecipeListRules.Filter(Sample, null, null, "Veiga Soares", null).Count);
        Assert.Single(RecipeListRules.Filter(Sample, null, null, null, RecipeListRules.NotControlled));
        Assert.Equal(3, RecipeListRules.Filter(Sample, "", "Todos", "Todos", "Todos").Count);
    }

    [Fact]
    public void Estoque_e_fornecedores_em_texto()
    {
        Assert.Equal("Não controlado", Sample[2].StockText);
        Assert.Equal("-109", Sample[0].StockText);
        Assert.Equal("Atacadão, Veiga Soares", Sample[1].SuppliersText);
    }

    [Fact]
    public void Paginacao_ajusta_a_pagina()
    {
        var all = Enumerable.Range(1, 25).ToList();
        var (items, idx, count) = RecipeListRules.Page(all, 2, 10);
        Assert.Equal(3, count);
        Assert.Equal(5, items.Count);
        Assert.Equal(2, idx);
        Assert.Equal(2, RecipeListRules.Page(all, 99, 10).PageIndex);
        Assert.Equal(1, RecipeListRules.Page(new List<int>(), 3, 10).PageCount);
    }
}
