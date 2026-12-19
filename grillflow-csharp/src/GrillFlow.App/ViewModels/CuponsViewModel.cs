using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de cupons de desconto (código, % ou valor fixo, validade, mínimo e limite de usos).</summary>
public sealed partial class CuponsViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public CuponsViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<Coupon> Coupons { get; } = new();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private Coupon? editing;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Code}" : "Novo cupom";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Criar cupom";

    [ObservableProperty]
    private string codeText = "";

    /// <summary>true = percentual; false = valor fixo em reais.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(ValueLabel))]
    private bool isPercent = true;

    public string ValueLabel => IsPercent ? "Desconto (%)" : "Desconto (R$)";

    [ObservableProperty]
    private string valueText = "";

    [ObservableProperty]
    private string minOrderText = "";

    [ObservableProperty]
    private string validFromText = "";

    [ObservableProperty]
    private string validUntilText = "";

    [ObservableProperty]
    private string maxUsesText = "";

    [ObservableProperty]
    private bool isActive = true;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetCouponsAsync();
        Coupons.Clear();
        foreach (var c in list) Coupons.Add(c);
    }

    private void ResetForm()
    {
        Editing = null;
        CodeText = ValueText = MinOrderText = ValidFromText = ValidUntilText = MaxUsesText = "";
        IsPercent = true;
        IsActive = true;
    }

    [RelayCommand]
    private void Edit(Coupon? coupon)
    {
        if (coupon is null) return;
        ErrorMessage = null;
        Editing = coupon;
        CodeText = coupon.Code;
        IsPercent = coupon.IsPercent;
        ValueText = coupon.Value.ToString("0.##", PtBr);
        MinOrderText = coupon.MinOrder > 0 ? coupon.MinOrder.ToString("0.00", PtBr) : "";
        ValidFromText = ToBr(coupon.ValidFrom);
        ValidUntilText = ToBr(coupon.ValidUntil);
        MaxUsesText = coupon.MaxUses is { } m ? ((int)m).ToString(PtBr) : "";
        IsActive = coupon.Active;
    }

    [RelayCommand]
    private void CancelEdit()
    {
        ErrorMessage = null;
        ResetForm();
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        var code = CodeText.Trim().ToUpperInvariant();
        if (code.Length < 3) { ErrorMessage = "Informe o código do cupom (mínimo 3 caracteres)."; return; }

        if (!PriceAdjustment.TryParseAmount(ValueText, out var value) || value <= 0)
        { ErrorMessage = "Informe o valor do desconto."; return; }
        if (IsPercent && value > 100) { ErrorMessage = "O desconto percentual não pode passar de 100%."; return; }

        decimal minOrder = 0m;
        if (!string.IsNullOrWhiteSpace(MinOrderText) && (!PriceAdjustment.TryParseAmount(MinOrderText, out minOrder) || minOrder < 0))
        { ErrorMessage = "Pedido mínimo inválido."; return; }

        if (!TryIsoDate(ValidFromText, out var from)) { ErrorMessage = "Data inicial inválida (use dd/mm/aaaa)."; return; }
        if (!TryIsoDate(ValidUntilText, out var until)) { ErrorMessage = "Data final inválida (use dd/mm/aaaa)."; return; }
        if (from != null && until != null && string.CompareOrdinal(from, until) > 0)
        { ErrorMessage = "A data final é anterior à inicial."; return; }

        int? maxUses = null;
        if (!string.IsNullOrWhiteSpace(MaxUsesText))
        {
            if (!int.TryParse(MaxUsesText.Trim(), NumberStyles.None, PtBr, out var uses) || uses < 1)
            { ErrorMessage = "Limite de usos inválido."; return; }
            maxUses = uses;
        }

        var type = IsPercent ? Coupon.PercentType : Coupon.FixedType;
        var editingId = Editing?.Id;
        await RunBusyAsync(async () =>
        {
            if (editingId is null)
                await _api.CreateCouponAsync(new { code, type, value, minOrder, validFrom = from, validUntil = until, maxUses, active = IsActive });
            else
                await _api.UpdateCouponAsync(new { id = editingId, code, type, value, minOrder, validFrom = from, validUntil = until, maxUses, active = IsActive });
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task RemoveAsync(Coupon? coupon)
    {
        if (coupon is null) return;
        if (!_dialogs.Confirm($"Apagar o cupom \"{coupon.Code}\"? Pedidos antigos continuam com o desconto já dado.", "Apagar cupom")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveCouponAsync(coupon.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == coupon.Id) ResetForm();
    }

    /// <summary>"dd/mm/aaaa" (ou vazio) → "aaaa-mm-dd" (ou null). false se o texto é inválido.</summary>
    private static bool TryIsoDate(string text, out string? iso)
    {
        iso = null;
        if (string.IsNullOrWhiteSpace(text)) return true;
        if (!DateOnly.TryParseExact(text.Trim(), "dd/MM/yyyy", PtBr, DateTimeStyles.None, out var d)) return false;
        iso = d.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        return true;
    }

    private static string ToBr(string? iso) =>
        DateOnly.TryParseExact(iso, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)
            ? d.ToString("dd/MM/yyyy", PtBr)
            : "";
}
