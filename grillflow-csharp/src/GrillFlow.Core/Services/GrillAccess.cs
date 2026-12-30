namespace GrillFlow.Core.Services;

public static class GrillAccess
{
    public const string RoleAdmin = "grill_admin";
    public const string RoleFlowOsAdmin = "flowos_admin";
    public const string RoleGarcom = "grill_garcom";
    public const string RoleCaixa = "grill_caixa";
    public const string RoleCozinheiro = "grill_cozinheiro";

    /// <summary>Permissão avulsa (não é tela): liberar desconto a quem não é administrador.</summary>
    public const string GiveDiscountKey = "DarDesconto";

    public static readonly string[] PrimaryModules =
        ["Caixa", "Mesas", "Comandas", "Delivery"];

    public static readonly string[] SecondaryModules =
    [
        "SyncConflicts", "Settings",
    ];

    /// <summary>
    /// Módulos escondidos do PDV desktop para todos os usuários, inclusive administradores.
    /// As telas continuam no código: para reativar um módulo, basta tirar a chave daqui.
    /// </summary>
    public static readonly IReadOnlySet<string> HiddenModules = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        // Delivery ("Clientes" abre a tela de delivery)
        "Delivery", "Clientes", "Entregadores", "AreasEntrega", "AcertoEntregadores", "RelVendasEntrega",
        // Estoque
        "Estoque", "GruposIngrediente", "MovEstoque", "FichaTecnica", "Ingredientes", "NotasEntrada", "OrdemCompra",
        "RelPosicaoEstoque", "RelListaCompras", "RelItensConsumidos",
        // DRE
        "RelDre",
        // Franquia
        "FranFaturamento", "FranCanais",
        // Cupons de desconto
        "Cupons", "RelCupons",
        // Assinatura
        "Plans",
        // Escondidas por enquanto: o restaurante ainda não usa (financeiro fica no painel web).
        // "Comandas" da gaveta não entra aqui: é a mesma chave da aba de operação.
        "Variacoes", "Opcoes", "PrecosLote", "CanaisVenda", "DadosFiscais", "StatusVenda",
        "AcertoGarcons", "Contas", "CategoriasFin", "Lancamentos", "Fornecedores", "MetodosPagamento",
        "RelFluxoCaixa",
    };

    public static bool IsHidden(string moduleKey) => HiddenModules.Contains(moduleKey);

    /// <summary>
    /// Telas só do administrador da plataforma (<see cref="RoleFlowOsAdmin"/>): nem o gerente da loja
    /// nem permissão marcada liberam. "Retaguarda" é a mesma tela de "Configuracoes".
    /// </summary>
    public static readonly IReadOnlySet<string> PlatformOnlyModules = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "DadosLoja", "Configuracoes", "Retaguarda", "MotivosCancelamento", "Turnos",
    };

    public static bool IsPlatformOnly(string moduleKey) => PlatformOnlyModules.Contains(moduleKey);

    /// <summary>Telas de catálogo e configuração da loja (gaveta lateral): só administradores.</summary>
    public static readonly string[] StoreAdminModules =
    [
        "Categorias", "Variacoes", "Opcoes", "Produtos", "PrecosLote",
        "AreasEntrega", "CanaisVenda", "Configuracoes", "Cupons", "DadosLoja", "DadosFiscais",
        "Entregadores", "Garcons", "MesasCadastro", "MotivosCancelamento", "StatusVenda", "Turnos", "Usuarios",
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

    /// <summary>Catálogo da tela de permissões (mesmas chaves do servidor: grill/employee_access.js).</summary>
    public static readonly IReadOnlyList<PermissionGroup> PermissionGroups =
    [
        new("Vendas", [("Caixa", "Caixa & Balcão"), ("Mesas", "Mesas"), ("Comandas", "Comandas"), ("Delivery", "Delivery"), ("Clientes", "Clientes"), (GiveDiscountKey, "Dar desconto")]),
        new("Produtos", [("Categorias", "Categorias"), ("Variacoes", "Variações & Tamanhos"), ("Opcoes", "Opções"), ("Produtos", "Produtos"), ("PrecosLote", "Alteração rápida de preços")]),
        new("Financeiro", [
            ("AcertoEntregadores", "Acerto de entregadores"), ("AcertoGarcons", "Acerto de garçons"), ("Contas", "Contas"),
            ("CategoriasFin", "Categorias financeiras"), ("Lancamentos", "Lançamentos financeiros"), ("Fornecedores", "Fornecedores"),
            ("FrentesCaixa", "Frentes de caixas"), ("FormasPagamento", "Formas de pagamento"), ("MetodosPagamento", "Métodos de pagamento")]),
        new("Relatórios", [
            ("RelCupons", "Cupons gerados"), ("RelDre", "DRE"), ("RelFluxoCaixa", "Fluxo de caixa"), ("RelItensConsumidos", "Itens consumidos"),
            ("RelItensVendidos", "Itens vendidos"), ("RelListaCompras", "Lista de compras"), ("RelPosicaoEstoque", "Posição de estoque"),
            ("RelVendasEntrega", "Vendas por área de entrega"), ("RelVendasPagamento", "Vendas por forma de pagamento"), ("RelVendasPeriodo", "Vendas por período")]),
        new("Controle de estoque", [
            ("GruposIngrediente", "Grupos de ingrediente"), ("MovEstoque", "Movimentações de estoque"), ("FichaTecnica", "Ficha técnica"),
            ("Ingredientes", "Ingredientes e insumos"), ("NotasEntrada", "Notas de entrada"), ("OrdemCompra", "Ordem de compra")]),
        new("Opções da loja", [
            ("AreasEntrega", "Áreas de entrega"), ("CanaisVenda", "Canais de venda"), ("Configuracoes", "Configurações"), ("Cupons", "Cupons de desconto"),
            ("DadosLoja", "Dados da loja"), ("DadosFiscais", "Dados fiscais"), ("Entregadores", "Entregadores"), ("Garcons", "Garçons"),
            ("MesasCadastro", "Cadastro de mesas"), ("MotivosCancelamento", "Motivos de cancelamento"), ("StatusVenda", "Status das vendas"),
            ("Turnos", "Turnos"), ("Usuarios", "Gerenciamento de usuários")]),
        new("Dashboard Franquia", [("FranFaturamento", "Faturamento"), ("FranCanais", "Canais")]),
    ];

    public static bool IsStoreAdminModule(string moduleKey) =>
        StoreAdminModules.Contains(moduleKey, StringComparer.OrdinalIgnoreCase);

    public static bool IsAdmin(string? role) =>
        role is RoleAdmin or RoleFlowOsAdmin or "admin";

    /// <summary>
    /// Receber, dar desconto, cancelar mesa e remover item enviado. Garçom e cozinheiro não podem
    /// (mesma regra do servidor: grill/cashier_rules.js).
    /// </summary>
    public static bool CanHandleMoney(string? role) => role is not (RoleGarcom or RoleCozinheiro);

    public static bool CanHandleMoney(ISessionStore session) =>
        CanHandleMoney(session.User?.Role ?? session.Context?.User?.Role);

    /// <summary>
    /// Administrador sempre; os demais só com a permissão marcada (mesma regra do servidor:
    /// grill/employee_access.js).
    /// </summary>
    public static bool CanGiveDiscount(string? role, IReadOnlyCollection<string>? permissions) =>
        IsAdmin(role) ||
        (CanHandleMoney(role) && permissions?.Contains(GiveDiscountKey, StringComparer.OrdinalIgnoreCase) == true);

    public static bool CanGiveDiscount(ISessionStore session) =>
        CanGiveDiscount(session.User?.Role ?? session.Context?.User?.Role, session.Context?.User?.Permissions);

    public static bool IsPrimaryModule(string moduleKey) =>
        PrimaryModules.Contains(moduleKey, StringComparer.OrdinalIgnoreCase);

    public static string HomeRouteForRole(string? role) => role switch
    {
        RoleGarcom => "Mesas",
        RoleCaixa => "Caixa",
        RoleCozinheiro => "Mesas",
        RoleAdmin or RoleFlowOsAdmin or "admin" => "Caixa",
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
        if (IsHidden(moduleKey)) return false;
        if (IsPlatformOnly(moduleKey)) return role == RoleFlowOsAdmin;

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

    /// <summary>
    /// Como <see cref="CanAccessModule(string?, string)"/>, mas respeitando a lista de permissões do usuário:
    /// administrador sempre tem tudo; lista presente libera só o que está nela; null mantém o padrão do cargo.
    /// </summary>
    public static bool CanAccessModule(string? role, string moduleKey, IReadOnlyCollection<string>? permissions)
    {
        if (permissions == null || IsAdmin(role)) return CanAccessModule(role, moduleKey);
        if (IsHidden(moduleKey) || IsPlatformOnly(moduleKey)) return false;
        if (IsAlwaysAllowed(moduleKey)) return true;
        return permissions.Contains(moduleKey, StringComparer.OrdinalIgnoreCase);
    }

    /// <summary>Atalho para a sessão atual (papel + permissões do usuário logado).</summary>
    public static bool CanAccessModule(ISessionStore session, string moduleKey)
    {
        var role = session.User?.Role ?? session.Context?.User?.Role;
        return CanAccessModule(role, moduleKey, session.Context?.User?.Permissions);
    }

    private static bool IsAlwaysAllowed(string moduleKey) =>
        moduleKey.Equals("CommandCenter", StringComparison.OrdinalIgnoreCase) ||
        moduleKey.Equals("Login", StringComparison.OrdinalIgnoreCase) ||
        moduleKey.Equals("Support", StringComparison.OrdinalIgnoreCase) ||
        moduleKey.Equals("ChangePassword", StringComparison.OrdinalIgnoreCase);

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

public sealed record PermissionGroup(string Title, IReadOnlyList<(string Key, string Label)> Items);
