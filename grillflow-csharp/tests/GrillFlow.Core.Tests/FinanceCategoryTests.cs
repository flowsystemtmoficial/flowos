using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class FinanceCategoryTests
{
    [Fact]
    public void Maps_server_json_and_labels()
    {
        var list = JsonSerializer.Deserialize<List<FinanceCategory>>(
            """[{"id":"a1","name":"Vendas","type":"receita","active":true},{"id":"b2","name":"Aluguel","type":"despesa"}]""")!;
        Assert.Equal("a1", list[0].Id);
        Assert.Equal("Receita", list[0].TypeLabel);
        Assert.False(list[0].IsExpense);
        Assert.Equal("Despesa", list[1].TypeLabel);
        Assert.True(list[1].Active);
    }

    [Fact]
    public void Maps_color_parent_and_order()
    {
        var list = JsonSerializer.Deserialize<List<FinanceCategory>>(
            """[{"id":"p","name":"Fornecedores","type":"despesa","color":"#ff0000","sortOrder":2},{"id":"c","name":"Danos","type":"despesa","parentId":"p"}]""")!;
        Assert.Equal("#ff0000", list[0].Color);
        Assert.Equal(2, list[0].SortOrder);
        Assert.False(list[0].IsSubcategory);
        Assert.True(list[1].IsSubcategory);
        Assert.Equal("p", list[1].ParentId);
    }
}
