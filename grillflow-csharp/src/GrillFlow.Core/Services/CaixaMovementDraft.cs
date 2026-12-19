namespace GrillFlow.Core.Services;

public enum CaixaMovementKind
{
    Retirada,
    Reforco,
    Transferencia,
}

/// <summary>Dados informados no diálogo de retirada ou reforço.</summary>
public sealed record CaixaMovementResult(decimal Amount, string? Description, string? ToCaixaId = null);

/// <summary>Frente de caixa aberta que pode receber uma transferência.</summary>
public sealed record CaixaTransferTarget(string Id, string Label);

/// <summary>Validação de retirada (sangria) e reforço (suprimento) de caixa.</summary>
public static class CaixaMovementDraft
{
    public const int MaxDescriptionLength = 200;

    public static string Title(CaixaMovementKind kind) =>
        kind switch
        {
            CaixaMovementKind.Retirada => "Retirada de frente de caixa",
            CaixaMovementKind.Reforco => "Reforço de frente de caixa",
            _ => "Transferência entre frentes de caixa",
        };

    public static string DefaultDescription(CaixaMovementKind kind) =>
        kind switch
        {
            CaixaMovementKind.Retirada => "Sangria PDV",
            CaixaMovementKind.Reforco => "Suprimento PDV",
            _ => "",
        };

    /// <param name="currentBalance">Saldo atual: uma retirada não pode passar dele.</param>
    public static string? Validate(
        CaixaMovementKind kind, string? rawAmount, string? description, decimal currentBalance, out CaixaMovementResult? result,
        string? toCaixaId = null)
    {
        result = null;
        if (!CaixaOpeningDraft.TryParseBalance(rawAmount, out var amount) || amount <= 0)
            return "Informe um valor maior que zero, por exemplo 50,00.";
        if (kind != CaixaMovementKind.Reforco && amount > currentBalance)
            return $"O valor passa do saldo do caixa ({CaixaClosingDraft.Money(currentBalance)}).";

        if (kind == CaixaMovementKind.Transferencia && string.IsNullOrWhiteSpace(toCaixaId))
            return "Escolha a frente de caixa de destino.";

        var text = description?.Trim();
        if (string.IsNullOrEmpty(text)) text = DefaultDescription(kind);
        else if (text.Length > MaxDescriptionLength) text = text[..MaxDescriptionLength];

        result = new CaixaMovementResult(amount, text, kind == CaixaMovementKind.Transferencia ? toCaixaId : null);
        return null;
    }
}
