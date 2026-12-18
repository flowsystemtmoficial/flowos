using System.Globalization;
using System.Text;
using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

public static class GrillUsernames
{
    public static string SuggestFromName(string? fullName)
    {
        var parts = (fullName ?? "").Trim().ToLowerInvariant()
            .Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (parts.Length == 0) return "";

        var baseName = Normalize(parts[0]);
        if (parts.Length > 1) baseName += "." + Normalize(parts[^1]);
        return baseName;
    }

    public static string SuggestPassword(string? cargo)
    {
        var role = Normalize(cargo ?? "garcom").ToLowerInvariant();
        if (string.IsNullOrEmpty(role)) role = "garcom";
        return role + "123";
    }

    public static string AppLabel(string? app) => app switch
    {
        "fitflow" => "FitFlow",
        "grillflow" => "GrillFlow",
        "barberflow" => "Agenda OS",
        "guardian" or "tracker" => "Sentinela GPS",
        "flowos" => "FlowOS",
        _ => string.IsNullOrWhiteSpace(app) ? "outro produto" : app,
    };

    public static string FormatTaken(string username, UsernameCheckResult check)
    {
        var product = string.IsNullOrWhiteSpace(check.Product)
            ? AppLabel(check.App)
            : check.Product;
        var msg = $"O usuário \"{username}\" já está em uso no {product}.";
        if (check.Suggestions is { Count: > 0 })
            msg += " Tente: " + string.Join(", ", check.Suggestions);
        return msg;
    }

    public static string FormatCredentials(string username, string password) =>
        "Passe estes dados para o colaborador entrar no app:\n\n" +
        $"Usuário: {username}\nSenha: {password}\n\n" +
        "No primeiro login será pedida a troca de senha.";

    private static string Normalize(string value) =>
        string.Concat(value.Normalize(NormalizationForm.FormD)
            .Where(c => CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark)
            .Where(char.IsLetterOrDigit));
}
