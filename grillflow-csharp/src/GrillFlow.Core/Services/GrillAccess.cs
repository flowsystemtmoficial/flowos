namespace GrillFlow.Core.Services;

public static class GrillAccess
{
    public const string RoleAdmin = "grill_admin";
    public const string RoleFlowOsAdmin = "flowos_admin";
    public const string RoleGarcom = "grill_garcom";
    public const string RoleCaixa = "grill_caixa";
    public const string RoleCozinheiro = "grill_cozinheiro";

    public static readonly string[] PrimaryModules =
        ["Caixa", "Mesas", "Comandas", "Delivery"];

    public static readonly string[] SecondaryModules =
    [
        "SyncConflicts", "Settings",
    ];

    /// <summary>Telas de catálogo e configuração da loja (gaveta lateral): só administradores.</summary>
    public static readonly string[] StoreAdminModules =
    [
        "Categorias", "Variacoes", "Opcoes", "Produtos", "PrecosLote",
        "AreasEntrega", "CanaisVenda", "Configuracoes", "Cupons", "DadosLoja", "DadosFiscais",
        // Financeiro
        "AcertoEntregadores", "AcertoGarcons", "Contas", "CategoriasFin", "Lancamentos", "Fornecedores", "FrentesCaixa", "FormasPagamento", "MetodosPagamento",
        // Estoque
        "GruposIngrediente", "MovEstoque", "FichaTecnica", "Ingredientes", "NotasEntrada", "OrdemCompra",
        // Relatórios
        "RelDre", "RelFluxoCaixa", "RelItensVendidos", "RelPosicaoEstoque", "RelVendasPagamento", "RelVendasPeriodo",
        "RelCupons", "RelItensConsumidos", "RelListaCompras", "RelVendasEntrega",
        // Dashboard Franquia
        "FranFaturamento", "FranCanais",
    ];

    public static bool IsStoreAdminModule(string moduleKey) =>
        StoreAdminModules.Contains(moduleKey, StringComparer.OrdinalIgnoreCase);

    public static bool IsAdmin(string? role) =>
        role is RoleAdmin or RoleFlowOsAdmin or "admin";

    public static bool IsPrimaryModule(string moduleKey) =>
        PrimaryModules.Contains(moduleKey, StringComparer.OrdinalIgnoreCase);

    public static string HomeRouteForRole(string? role) => role switch
    {
        RoleGarcom => "Mesas",
        RoleCaixa => "Caixa",
        RoleCozinheiro => "Delivery",
        _ => "CommandCenter",
    };

    public static bool NeedsPasswordChange(ISessionStore session) =>
        session.User?.NeedsPasswordChange == true;

    public static string RouteAfterAuth(ISessionStore session)
    {
        if (NeedsPasswordChange(session)) return "ChangePassword";
        var role = session.User?.Role ?? session.Context?.User?.Role;
        return HomeRouteForRole(role);
    }

    public static bool CanAccessModule(string? role, string moduleKey)
    {
        if (string.Equals(moduleKey, "CommandCenter", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(moduleKey, "Login", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(moduleKey, "Support", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(moduleKey, "ChangePassword", StringComparison.OrdinalIgnoreCase))
            return true;

        if (IsAdmin(role)) return true;
        if (IsStoreAdminModule(moduleKey)) return false;

        return role switch
        {
            RoleGarcom => moduleKey is "Mesas" or "Comandas" or "Delivery" or "Clientes" or "Settings",
            RoleCaixa => moduleKey is "Caixa" or "Mesas" or "Comandas" or "Delivery" or "Clientes" or "Settings",
            RoleCozinheiro => moduleKey is "Mesas" or "Delivery" or "Settings",
            _ => moduleKey is not "SyncConflicts",
        };
    }

    public static string FormatDisplayName(string? username, string? email)
    {
        if (!string.IsNullOrWhiteSpace(username))
        {
            return string.Join(' ', username.Trim().Replace('.', ' ').Split(' ', StringSplitOptions.RemoveEmptyEntries)
                .Select(p => char.ToUpperInvariant(p[0]) + p[1..].ToLowerInvariant()));
        }
        if (!string.IsNullOrWhiteSpace(email) && email.Contains('@'))
        {
            return FormatDisplayName(email.Split('@')[0], null);
        }
        return "Usuário";
    }
}
