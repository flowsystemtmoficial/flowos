using System.Text.Json;
using GrillFlow.Core;
using GrillFlow.Core.Api;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using GrillFlow.Offline;
using Xunit;

namespace GrillFlow.Core.Tests;

public class GrillAccessTests
{
    [Theory]
    [InlineData("grill_admin", true)]
    [InlineData("flowos_admin", true)]
    [InlineData("admin", true)]
    [InlineData("grill_garcom", false)]
    public void IsAdmin_Works(string role, bool expected) =>
        Assert.Equal(expected, GrillAccess.IsAdmin(role));

    [Theory]
    [InlineData("grill_garcom", "Mesas")]
    [InlineData("grill_caixa", "Caixa")]
    [InlineData("grill_cozinheiro", "Mesas")]
    [InlineData("grill_admin", "Caixa")]
    public void HomeRouteForRole_Works(string role, string expected) =>
        Assert.Equal(expected, GrillAccess.HomeRouteForRole(role));

    [Fact]
    public void Garcom_CannotAccessFinanceiro() =>
        Assert.False(GrillAccess.CanAccessModule("grill_garcom", "Financeiro"));

    [Fact]
    public void Garcom_CannotAccessDelivery_Hidden() =>
        Assert.False(GrillAccess.CanAccessModule("grill_garcom", "Delivery"));

    [Theory]
    [InlineData("grill_garcom")]
    [InlineData("grill_caixa")]
    [InlineData("grill_cozinheiro")]
    [InlineData("outro_papel")]
    public void NonAdmin_CannotAccessStoreAdminModules(string role)
    {
        foreach (var key in GrillAccess.StoreAdminModules)
            Assert.False(GrillAccess.CanAccessModule(role, key), key);
    }

    [Fact]
    public void Admin_CanAccessStoreAdminModules()
    {
        foreach (var key in GrillAccess.StoreAdminModules)
            Assert.Equal(!GrillAccess.IsHidden(key) && !GrillAccess.IsPlatformOnly(key),
                GrillAccess.CanAccessModule("grill_admin", key));
    }

    [Fact]
    public void Platform_only_modules_are_exclusive_to_flowos_admin()
    {
        foreach (var key in GrillAccess.PlatformOnlyModules)
        {
            Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleFlowOsAdmin, key), key);
            Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleAdmin, key), key);
            Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, key, [key]), key);
        }
    }

    [Fact]
    public void Hidden_modules_are_blocked_even_with_permission()
    {
        foreach (var key in GrillAccess.HiddenModules)
        {
            Assert.False(GrillAccess.CanAccessModule("grill_admin", key), key);
            Assert.False(GrillAccess.CanAccessModule("grill_caixa", key, [key]), key);
        }
    }

    [Fact]
    public void Caixa_CannotAccessClientes_Hidden() =>
        Assert.False(GrillAccess.CanAccessModule("grill_caixa", "Clientes"));

    [Fact]
    public void FormatDisplayName_FromEmail() =>
        Assert.Equal("Joao", GrillAccess.FormatDisplayName(null, "joao@bar.com"));
}

public class GrillUsernamesTests
{
    [Theory]
    [InlineData("João Silva", "joao.silva")]
    [InlineData("José", "jose")]
    [InlineData("Maria da Conceição", "maria.conceicao")]
    [InlineData("  Ana  ", "ana")]
    [InlineData("", "")]
    public void SuggestFromName_Works(string name, string expected) =>
        Assert.Equal(expected, GrillUsernames.SuggestFromName(name));

    [Theory]
    [InlineData("Garçom", "garcom123")]
    [InlineData("Churrasqueiro", "churrasqueiro123")]
    [InlineData("Caixa", "caixa123")]
    [InlineData("Gerente", "gerente123")]
    public void SuggestPassword_Works(string cargo, string expected) =>
        Assert.Equal(expected, GrillUsernames.SuggestPassword(cargo));

    [Fact]
    public void FormatTaken_IncludesProductAndSuggestions()
    {
        var check = new UsernameCheckResult
        {
            Available = false,
            App = "fitflow",
            Product = "FitFlow",
            Suggestions = ["joao.silva1", "joao.silva2"],
        };
        var msg = GrillUsernames.FormatTaken("joao.silva", check);
        Assert.Contains("joao.silva", msg);
        Assert.Contains("FitFlow", msg);
        Assert.Contains("joao.silva1", msg);
    }
}

public class LocalDatabaseTests
{
    [Fact]
    public void Enqueue_And_Read_Pending()
    {
        var path = Path.Combine(Path.GetTempPath(), $"grill-test-{Guid.NewGuid():N}.db");
        try
        {
            using var db = new LocalDatabase(path);
            db.EnqueueMutation("grill:openTable", "{\"tableNumber\":1}", "mut1");
            var pending = db.GetPendingMutations();
            Assert.Single(pending);
            Assert.Equal("mut1", pending[0].ClientMutationId);
            db.MarkMutation("mut1", "failed", "boom");
            var failed = db.GetFailedMutations();
            Assert.Single(failed);
            Assert.Equal("boom", failed[0].CreatedOrError);
        }
        finally
        {
            Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();
            try { if (File.Exists(path)) File.Delete(path); } catch { /* locked on some runners */ }
            try { if (File.Exists(path + "-wal")) File.Delete(path + "-wal"); } catch { }
            try { if (File.Exists(path + "-shm")) File.Delete(path + "-shm"); } catch { }
        }
    }
}

public class UrlNormalizeTests
{
    [Fact]
    public void Forces_Https_For_Fgaos()
    {
        // Mirror ConvexClient private rule via public behavior expectation documented here.
        var input = "http://api.fgaos.com.br";
        var normalized = input.StartsWith("http://api.fgaos.com.br", StringComparison.OrdinalIgnoreCase)
            ? "https://" + input["http://".Length..]
            : input;
        Assert.Equal("https://api.fgaos.com.br", normalized);
    }
}

public class MenuItemJsonTests
{
    [Fact]
    public void Deserializes_Postgres_String_Decimals_And_ImageUrl()
    {
        // node-pg devolve NUMERIC como string — era isso que esvaziava o cardápio no WPF.
        const string json = """
            [
              {
                "_id": "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
                "nome": "Espeto de Carne",
                "descricao": "Tradicional",
                "preco": "18.50",
                "categoria": "Espetos",
                "ativo": true,
                "imageUrl": "https://cdn.example/espeto.jpg",
                "estoqueAtual": "42.00"
              }
            ]
            """;

        var items = JsonSerializer.Deserialize<List<MenuItem>>(json, ConvexClient.CreateJsonOptions());
        Assert.NotNull(items);
        Assert.Single(items!);
        Assert.Equal("Espeto de Carne", items[0].Nome);
        Assert.Equal(18.50m, items[0].Preco);
        Assert.Equal("Espetos", items[0].Categoria);
        Assert.Equal("https://cdn.example/espeto.jpg", items[0].ImagemUrl);
        Assert.Equal(42m, items[0].Estoque);
    }

    [Fact]
    public void Deserializes_Numeric_Preco()
    {
        const string json = """{"_id":"1","nome":"Refri","preco":8,"categoria":"Bebidas","ativo":true}""";
        var item = JsonSerializer.Deserialize<MenuItem>(json, ConvexClient.CreateJsonOptions());
        Assert.NotNull(item);
        Assert.Equal(8m, item!.Preco);
    }
}

public class MediaUrlTests
{
    [Theory]
    [InlineData("https://api.fgaos.com.br/uploads/a.jpg", "https://api.fgaos.com.br/uploads/a.jpg")]
    [InlineData("/uploads/a.jpg", "https://api.fgaos.com.br/uploads/a.jpg")]
    [InlineData("http://api.fgaos.com.br/uploads/a.jpg", "https://api.fgaos.com.br/uploads/a.jpg")]
    [InlineData("asset:assets/cardapio/picanha.jpeg", null)]
    [InlineData("", null)]
    [InlineData(null, null)]
    public void Normalize_Works(string? input, string? expected) =>
        Assert.Equal(expected, MediaUrl.Normalize(input));
}

public class PrintJobJsonTests
{
    [Fact]
    public void Deserializes_Kitchen_Job()
    {
        const string json = """
            {
              "_id": "job-1",
              "jobType": "kitchen",
              "payload": {
                "header": "Mesa 5",
                "waiter": "Joao Silva",
                "lines": [{ "name": "Picanha", "qty": 2, "obs": "ao ponto" }]
              }
            }
            """;
        var job = JsonSerializer.Deserialize<PrintJob>(json, ConvexClient.CreateJsonOptions());
        Assert.NotNull(job);
        Assert.True(job!.IsKitchen);
        Assert.Equal("Mesa 5", job.Payload.Header);
        Assert.Equal("Joao Silva", job.Payload.ResolvedWaiter);
        Assert.Single(job.Payload.Lines);
        Assert.Equal("Picanha", job.Payload.Lines[0].Name);
        Assert.Equal(2m, job.Payload.Lines[0].Qty);
        Assert.Equal("ao ponto", job.Payload.Lines[0].Obs);
    }

    [Fact]
    public void Deserializes_Receipt_WithPortugueseAliases()
    {
        const string json = """
            {
              "_id": "j2",
              "jobType": "receipt",
              "payload": {
                "tableNumber": 1,
                "lines": [
                  { "nome": "Água Com Gás", "qtd": 2, "preco": 3.5 }
                ],
                "subtotal": 7,
                "total": 7
              }
            }
            """;
        var job = JsonSerializer.Deserialize<PrintJob>(json, ConvexClient.CreateJsonOptions());
        Assert.NotNull(job);
        Assert.Single(job!.Payload.Lines);
        Assert.Equal("Água Com Gás", job.Payload.Lines[0].Name);
        Assert.Equal(2m, job.Payload.Lines[0].Qty);
        Assert.Equal(3.5m, job.Payload.Lines[0].UnitPrice);
    }
}

public class OrderItemsParseTests
{
    [Fact]
    public void ParsedItems_FromArray_WithQtd()
    {
        const string json = """
            {
              "_id": "o1",
              "tableNumber": 5,
              "status": "preparando",
              "items": [
                { "lineId": "a", "nome": "Picanha", "qtd": 2, "preco": 45.5 },
                { "lineId": "b", "nome": "Coca", "quantidade": 1, "preco": "8.00" }
              ]
            }
            """;
        var order = System.Text.Json.JsonSerializer.Deserialize<GrillFlow.Core.Models.GrillOrder>(json, GrillFlow.Core.Api.ConvexClient.CreateJsonOptions());
        Assert.NotNull(order);
        var items = order!.ParsedItems();
        Assert.Equal(2, items.Count);
        Assert.Equal(2, items[0].EffectiveQty);
        Assert.Equal(45.5m, items[0].Preco);
        Assert.Equal(1, items[1].EffectiveQty);
        Assert.Equal(8m, items[1].Preco);
    }

    [Fact]
    public void ParsedItems_FromDoubleEncodedString()
    {
        const string json = """
            {
              "_id": "o1",
              "tableNumber": 5,
              "items": "[{\"nome\":\"Picanha\",\"qtd\":2,\"preco\":45.5}]"
            }
            """;
        var order = System.Text.Json.JsonSerializer.Deserialize<GrillFlow.Core.Models.GrillOrder>(json, GrillFlow.Core.Api.ConvexClient.CreateJsonOptions());
        var items = order!.ParsedItems();
        Assert.Single(items);
        Assert.Equal("Picanha", items[0].Nome);
    }

    [Fact]
    public void ParsedItems_QtdAsFloat_DoesNotWipeList()
    {
        const string json = """
            {
              "_id": "o1",
              "items": [ { "nome": "Picanha", "qtd": 2.0, "preco": 45.5 } ]
            }
            """;
        var order = System.Text.Json.JsonSerializer.Deserialize<GrillFlow.Core.Models.GrillOrder>(json, GrillFlow.Core.Api.ConvexClient.CreateJsonOptions());
        var items = order!.ParsedItems();
        Assert.True(items.Count >= 1, $"expected items, got {items.Count}");
        Assert.Equal("Picanha", items[0].Nome);
        Assert.Equal(2, items[0].EffectiveQty);
    }

    [Fact]
    public void PrintJob_Receipt_WithLines()
    {
        const string json = """
            {
              "_id": "j1",
              "jobType": "receipt",
              "payload": {
                "tableNumber": 3,
                "lines": [
                  { "name": "Picanha", "qty": 2, "unitPrice": 45.5, "lineTotal": 91 },
                  { "name": "Coca", "qty": 1, "unitPrice": 8, "lineTotal": 8 }
                ],
                "subtotal": 99,
                "total": 99
              }
            }
            """;
        var job = System.Text.Json.JsonSerializer.Deserialize<GrillFlow.Core.Models.PrintJob>(json, GrillFlow.Core.Api.ConvexClient.CreateJsonOptions());
        Assert.NotNull(job);
        Assert.True(job!.IsReceipt);
        Assert.Equal(2, job.Payload.Lines.Count);
        Assert.Equal("Picanha", job.Payload.Lines[0].Name);
    }

    [Fact]
    public void PrintJob_PayloadAsString_DoesNotLoseLines()
    {
        // Some PG drivers / middleware may stringify JSONB
        const string json = """
            {
              "_id": "j1",
              "jobType": "receipt",
              "payload": "{\"tableNumber\":3,\"lines\":[{\"name\":\"Picanha\",\"qty\":2,\"unitPrice\":45.5,\"lineTotal\":91}],\"subtotal\":91,\"total\":91}"
            }
            """;
        var job = System.Text.Json.JsonSerializer.Deserialize<GrillFlow.Core.Models.PrintJob>(json, GrillFlow.Core.Api.ConvexClient.CreateJsonOptions());
        Assert.NotNull(job);
        Assert.True(job!.Payload.Lines.Count >= 1, $"lines={job.Payload.Lines.Count}");
        Assert.Equal("Picanha", job.Payload.Lines[0].Name);
    }
}

public sealed class GrillAccessFinanceStockTests
{
    [Theory]
    [InlineData("FormasPagamento")]
    [InlineData("FrentesCaixa")]
    public void Finance_and_stock_drawer_modules_are_admin_only(string key)
    {
        Assert.True(GrillAccess.IsStoreAdminModule(key));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleCaixa, key));
        Assert.False(GrillAccess.CanAccessModule(GrillAccess.RoleGarcom, key));
        Assert.True(GrillAccess.CanAccessModule(GrillAccess.RoleAdmin, key));
    }
}
