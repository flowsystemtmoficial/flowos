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
}
