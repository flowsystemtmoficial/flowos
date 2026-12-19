using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Uma linha da grade de cupons gerados, já formatada.</summary>
public sealed record CouponGeneratedRow(CouponUsageRow Coupon)
{
    public string Code => Coupon.Code;
    public string ValueText => CouponsReportRules.TypeValueText(Coupon);
    public string UsesText => CouponsReportRules.UsesText(Coupon);
    public string PeriodUsesText => Coupon.PeriodUses.ToString(CultureInfo.InvariantCulture);
    public string DiscountText => DriverSettlementRules.Money(Coupon.PeriodDiscount);
    public string ValidityText => CouponsReportRules.ValidityText(Coupon);
    public string StatusText => Coupon.StatusText;
}

/// <summary>Tela "Cupons gerados": filtros, totais e grade paginada (layout dos relatórios de notas).</summary>
public sealed partial class CuponsGeradosViewModel : ViewModelBase
{
    private const int PageSize = 15;

    private readonly GrillApiService _api;
    private List<CouponUsageRow> _filtered = new();

    public CuponsGeradosViewModel(GrillApiService api)
    {
        _api = api;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = today.AddDays(-6).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);

        foreach (var (value, label) in CouponsReportRules.PeriodKinds) PeriodKinds.Add(new FilterOption(value, label));
        foreach (var s in CouponsReportRules.Statuses) StatusOptions.Add(new FilterOption(s, s));
        foreach (var (value, label) in CouponsReportRules.SalesStatuses) SalesOptions.Add(new FilterOption(value, label));
        selectedPeriodKind = PeriodKinds[0];
        selectedStatus = StatusOptions[0];
        selectedSales = SalesOptions[0];
    }

    public ObservableCollection<FilterOption> PeriodKinds { get; } = new();
    public ObservableCollection<FilterOption> StatusOptions { get; } = new();
    public ObservableCollection<FilterOption> SalesOptions { get; } = new();
    public ObservableCollection<CouponGeneratedRow> Rows { get; } = new();

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private FilterOption selectedPeriodKind;
    [ObservableProperty] private FilterOption selectedStatus;
    [ObservableProperty] private FilterOption selectedSales;
    [ObservableProperty] private bool hasSearched;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(PageLabel))]
    private int page = 1;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(PageLabel))]
    private int pageCount = 1;

    [ObservableProperty] private string totalCountText = "0";
    [ObservableProperty] private string totalDiscountText = DriverSettlementRules.Money(0m);

    public string PageLabel => $"{Page}";
    public bool IsEmpty => HasSearched && _filtered.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(SearchCoreAsync);

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }

        var list = await _api.GetCouponsReportAsync(from, to, SelectedSales.Value);
        _filtered = CouponsReportRules.Filter(list, SelectedStatus.Value, SelectedPeriodKind.Value, from, to);

        TotalCountText = _filtered.Sum(c => c.PeriodUses).ToString(CultureInfo.InvariantCulture);
        TotalDiscountText = DriverSettlementRules.Money(_filtered.Sum(c => c.PeriodDiscount));
        PageCount = CouponsReportRules.PageCount(_filtered.Count, PageSize);
        HasSearched = true;
        ShowPage(1);
        OnPropertyChanged(nameof(IsEmpty));
    }

    private void ShowPage(int target)
    {
        Page = Math.Clamp(target, 1, PageCount);
        Rows.Clear();
        foreach (var c in CouponsReportRules.Page(_filtered, Page, PageSize)) Rows.Add(new CouponGeneratedRow(c));
    }

    [RelayCommand] private void FirstPage() => ShowPage(1);
    [RelayCommand] private void PreviousPage() => ShowPage(Page - 1);
    [RelayCommand] private void NextPage() => ShowPage(Page + 1);
    [RelayCommand] private void LastPage() => ShowPage(PageCount);
}
