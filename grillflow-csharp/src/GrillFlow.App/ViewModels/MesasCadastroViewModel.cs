using System.Collections.ObjectModel;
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

    [RelayCommand]
    private async Task AddAsync()
    {
        var text = _dialogs.Prompt("Número da nova mesa (1 a 999):", "Nova mesa");
        if (string.IsNullOrWhiteSpace(text)) return;
        if (!TryParseNumber(text, out var n))
        {
            ErrorMessage = "Informe um número de mesa entre 1 e 999.";
            return;
        }
        if (Items.Any(t => t.Number == n))
        {
            ErrorMessage = $"A mesa {n} já existe.";
            return;
        }
        await RunBusyAsync(() => SaveLayoutAsync(Items.Select(t => t.Number).Append(n).OrderBy(x => x).ToList()));
    }

    [RelayCommand]
    private async Task EditAsync(TableNumberItem? item)
    {
        if (item is null) return;
        var text = _dialogs.Prompt($"Novo número para a mesa {item.Number}:", "Alterar número da mesa", item.Number.ToString());
        if (string.IsNullOrWhiteSpace(text)) return;
        if (!TryParseNumber(text, out var to))
        {
            ErrorMessage = "Número inválido (use 1–999).";
            return;
        }
        if (to == item.Number) return;
        if (Items.Any(t => t.Number == to))
        {
            ErrorMessage = $"Já existe a mesa {to}.";
            return;
        }
        var from = item.Number;
        await RunBusyAsync(async () =>
        {
            try
            {
                await _api.RenumberTableAsync(from, to);
            }
            catch (Exception ex)
            {
                var msg = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
                if (msg.Contains("Já existe", StringComparison.OrdinalIgnoreCase))
                {
                    ErrorMessage = msg;
                    return;
                }
                // Mesa nunca aberta (não existe no banco): só o layout muda.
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
        if (!_dialogs.Confirm($"Remover a mesa {item.Number} do salão?", "Remover mesa")) return;
        await RunBusyAsync(() => SaveLayoutAsync(Items.Where(t => t.Number != item.Number).Select(t => t.Number).ToList()));
    }
}
