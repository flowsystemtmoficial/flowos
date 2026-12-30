using System.Collections.ObjectModel;
using System.Text.RegularExpressions;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro das mesas do salão (números). Cada alteração é salva na hora.</summary>
public sealed partial class MesasCadastroViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly OrgSettingsService _orgSettings;

    // Demais campos da configuração: reenviados como estão para não serem zerados ao salvar.
    private decimal _feePercent = 10;
    private bool _feeEnabled = true;
    private bool _deliveryEnabled = true;

    public MesasCadastroViewModel(GrillApiService api, IDialogService dialogs, OrgSettingsService orgSettings)
    {
        _api = api;
        _dialogs = dialogs;
        _orgSettings = orgSettings;
    }

    public ObservableCollection<TableNumberItem> Items { get; } = new();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var cfg = await _api.GetConfigAsync();
        if (cfg is null) return;
        _feePercent = cfg.ServiceFeePercent;
        _feeEnabled = cfg.ServiceFeeEnabled;
        _deliveryEnabled = cfg.DeliveryEnabled;
        Fill(OrgSettingsService.NormalizeNumbers(cfg.TableNumbers, cfg.TableCount));
    }

    private void Fill(IEnumerable<int> numbers)
    {
        Items.Clear();
        foreach (var n in numbers) Items.Add(new TableNumberItem(n));
    }

    private static bool TryParseNumber(string? text, out int n) =>
        int.TryParse(text?.Trim(), out n) && n is >= 1 and <= 999;

    private async Task SaveLayoutAsync(List<int> numbers)
    {
        await _api.UpdateConfigAsync(new
        {
            serviceFeePercent = _feePercent,
            serviceFeeEnabled = _feeEnabled,
            tableCount = numbers.Count,
            tableNumbers = numbers,
            deliveryEnabled = _deliveryEnabled,
        });
        _orgSettings.Apply(numbers.Count, _deliveryEnabled, _feePercent, _feeEnabled, numbers);
        Fill(numbers);
    }

    // Limite do servidor (normalizeTableNumbers corta a lista em 100).
    private const int MaxTables = 100;

    // "31", "1 a 30", "1-30", "da 1 à 30", "de 1 até 30".
    private static readonly Regex RangePattern = new(
        @"^\s*(?:d[ea]\s+)?(\d{1,3})(?:\s*(?:a|à|até|ate|-)\s*(\d{1,3}))?\s*$",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

    private static bool TryParseRange(string text, out int first, out int last)
    {
        first = last = 0;
        var match = RangePattern.Match(text);
        if (!match.Success) return false;
        var a = int.Parse(match.Groups[1].Value);
        var b = match.Groups[2].Success ? int.Parse(match.Groups[2].Value) : a;
        (first, last) = (Math.Min(a, b), Math.Max(a, b));
        return first >= 1;
    }

    private int SuggestNextNumber()
    {
        var used = Items.Select(t => t.Number).ToHashSet();
        var next = used.Count == 0 ? 1 : used.Max() + 1;
        return next <= 999 ? next : Enumerable.Range(1, 999).First(n => !used.Contains(n));
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        var text = _dialogs.Prompt(
            "Número da nova mesa (1 a 999).\nPara criar várias, digite o intervalo: 1 a 30.",
            "Nova mesa", SuggestNextNumber().ToString(), "Criar mesa");
        if (string.IsNullOrWhiteSpace(text)) return;
        if (!TryParseRange(text, out var first, out var last))
        {
            ErrorMessage = "Informe um número de 1 a 999 ou um intervalo, como 1 a 30.";
            return;
        }
        var existing = Items.Select(t => t.Number).ToHashSet();
        var range = Enumerable.Range(first, last - first + 1).ToList();
        var toAdd = range.Where(n => !existing.Contains(n)).ToList();
        if (toAdd.Count == 0)
        {
            ErrorMessage = first == last
                ? $"A mesa {first} já existe."
                : $"Todas as mesas de {first} a {last} já existem.";
            return;
        }
        if (existing.Count + toAdd.Count > MaxTables)
        {
            ErrorMessage = $"O salão aceita até {MaxTables} mesas.";
            return;
        }
        await RunBusyAsync(async () =>
        {
            await SaveLayoutAsync(existing.Concat(toAdd).OrderBy(x => x).ToList());
            var skipped = range.Count - toAdd.Count;
            if (skipped > 0)
                _dialogs.Info($"Mesas criadas: {toAdd.Count}. Já existiam e foram mantidas: {skipped}.");
        });
    }

    [RelayCommand]
    private async Task EditAsync(TableNumberItem? item)
    {
        if (item is null) return;
        var from = item.Number;
        await RunBusyAsync(async () =>
        {
            // Antes de pedir o número: o papel que já foi para a brasa guarda o número atual.
            if (await _api.IsTableBusyAsync(from))
            {
                ErrorMessage = $"A mesa {from} está ocupada. Feche a conta antes de alterar o número.";
                return;
            }
            var text = _dialogs.Prompt($"Novo número para a mesa {from}:", "Alterar número da mesa", from.ToString());
            if (string.IsNullOrWhiteSpace(text)) return;
            if (!TryParseNumber(text, out var to))
            {
                ErrorMessage = "Número inválido (use 1–999).";
                return;
            }
            if (to == from) return;
            if (Items.Any(t => t.Number == to))
            {
                ErrorMessage = $"A mesa {to} já existe.";
                return;
            }
            var numbers = Items.Select(t => t.Number == from ? to : t.Number).OrderBy(x => x).ToList();
            await SaveLayoutAsync(numbers);
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(TableNumberItem? item)
    {
        if (item is null) return;
        if (Items.Count <= 1)
        {
            ErrorMessage = "Mantenha ao menos uma mesa no salão.";
            return;
        }
        var number = item.Number;
        await RunBusyAsync(async () =>
        {
            if (await _api.IsTableBusyAsync(number))
            {
                ErrorMessage = $"A mesa {number} está ocupada. Feche a conta antes de remover.";
                return;
            }
            if (!_dialogs.Confirm($"Remover a mesa {number} do salão?", "Remover mesa")) return;
            await SaveLayoutAsync(Items.Where(t => t.Number != number).Select(t => t.Number).ToList());
        });
    }
}
