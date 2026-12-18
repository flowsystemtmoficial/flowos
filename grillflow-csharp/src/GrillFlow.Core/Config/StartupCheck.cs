namespace GrillFlow.Core.Config;

/// <summary>
/// Confere a configuração gerada por cliente (<c>appsettings.json</c>) ao abrir o app.
/// Um clone novo, sem passar pelo <c>run.cmd -Slug</c>, nasce do template com OrgSlug vazio.
/// </summary>
public static class StartupCheck
{
    public static IReadOnlyList<string> Problems(ApiOptions api)
    {
        var problems = new List<string>();
        if (string.IsNullOrWhiteSpace(api.OrgSlug))
            problems.Add("Api:OrgSlug está vazio — o app não sabe de qual restaurante é.");
        return problems;
    }

    public static string UserMessage(IReadOnlyList<string> problems) =>
        "Este app está sem configuração de cliente:\n\n• " + string.Join("\n• ", problems) +
        "\n\nLogo, nome, banco local e atualização automática podem ficar genéricos." +
        "\nGere o app com:  run.cmd -Slug <cliente>";
}
