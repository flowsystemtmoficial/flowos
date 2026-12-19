using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class IngredientGroupTreeTests
{
    private static IngredientGroup G(string id, string name, string? parent = null) =>
        new() { Id = id, Name = name, ParentId = parent };

    [Fact]
    public void Flatten_orders_parent_then_children_with_depth_and_path()
    {
        var rows = IngredientGroupTree.Flatten(
        [
            G("5", "Peixes"), G("3", "Embutidos", "2"), G("1", "Carnes"),
            G("4", "Frango", "1"), G("2", "Gado", "1"), G("6", "Legumes"),
        ]);

        Assert.Equal(["Carnes", "Frango", "Gado", "Embutidos", "Legumes", "Peixes"], rows.Select(r => r.Name));
        Assert.Equal([0, 1, 1, 2, 0, 0], rows.Select(r => r.Depth));
        Assert.Equal("Carnes › Gado › Embutidos", rows[3].Path);
        Assert.Equal(48, rows[3].IndentWidth);
    }

    [Fact]
    public void Flatten_treats_missing_parent_as_root_and_survives_cycles()
    {
        var orphan = IngredientGroupTree.Flatten([G("1", "Solto", "nao-existe")]);
        Assert.Single(orphan);
        Assert.Equal(0, orphan[0].Depth);

        // a ↔ b: nenhum é raiz; não pode travar.
        var cycle = IngredientGroupTree.Flatten([G("a", "A", "b"), G("b", "B", "a")]);
        Assert.True(cycle.Count <= 2);
    }

    [Fact]
    public void SelfAndDescendants_blocks_cycles_when_choosing_parent()
    {
        var all = new[] { G("1", "Carnes"), G("2", "Gado", "1"), G("3", "Embutidos", "2"), G("4", "Frango", "1") };
        var blocked = IngredientGroupTree.SelfAndDescendants(all, "2");
        Assert.Equal(new[] { "2", "3" }, blocked.OrderBy(x => x));
    }
}
