using System.Text.Json;
using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public class OptionGroupDefTests
{
    [Fact]
    public void Deserializa_grupo_global_do_servidor()
    {
        const string json = """
            {"id":"g1","nome":"Adicionais","tipo":"adicional","obrigatorio":false,"min":"0","max":2,"ativo":true,
             "opcoes":[{"nome":"Bacon","preco":3},{"nome":"Ovo","preco":0,"ativo":false}],"produtoIds":["p1","p2"]}
            """;
        var g = JsonSerializer.Deserialize<OptionGroupDef>(json)!;
        Assert.Equal("g1", g.Id);
        Assert.False(g.IsVariation);
        Assert.Equal(2, g.Max);
        Assert.Equal(["p1", "p2"], g.ProdutoIds);
        Assert.True(g.Opcoes[0].Ativo);
        Assert.False(g.Opcoes[1].Ativo);
    }
}
