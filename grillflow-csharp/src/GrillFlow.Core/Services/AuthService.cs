using GrillFlow.Core.Api;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

public interface ISessionStore
{
    string? Token { get; }
    string? RefreshToken { get; }
    AuthUserDto? User { get; }
    UserContext? Context { get; }
    bool IsAuthenticated { get; }
    event Action? Changed;
    void SetSession(LoginResponse response);
    void SetContext(UserContext? context);
    void ClearNeedsPasswordChange();
    void Clear();
}

public sealed class MemorySessionStore : ISessionStore
{
    private readonly object _gate = new();

    public string? Token { get; private set; }
    public string? RefreshToken { get; private set; }
    public AuthUserDto? User { get; private set; }
    public UserContext? Context { get; private set; }
    public bool IsAuthenticated => !string.IsNullOrWhiteSpace(Token);
    public event Action? Changed;

    public void SetSession(LoginResponse response)
    {
        lock (_gate)
        {
            Token = response.Token;
            RefreshToken = response.RefreshToken;
            User = response.User;
        }
        Changed?.Invoke();
    }

    public void SetContext(UserContext? context)
    {
        lock (_gate)
        {
            Context = context;
        }
        Changed?.Invoke();
    }

    public void ClearNeedsPasswordChange()
    {
        lock (_gate)
        {
            if (User != null) User.NeedsPasswordChange = false;
        }
        Changed?.Invoke();
    }

    public void Clear()
    {
        lock (_gate)
        {
            Token = null;
            RefreshToken = null;
            User = null;
            Context = null;
        }
        Changed?.Invoke();
    }
}

public sealed class FileSessionStore : ISessionStore
{
    private readonly string _path;
    private readonly MemorySessionStore _inner = new();

    public FileSessionStore(string? path = null)
    {
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GrillFlow");
        Directory.CreateDirectory(dir);
        _path = path ?? Path.Combine(dir, "session.json");
        Load();
        _inner.Changed += () => Changed?.Invoke();
    }

    public string? Token => _inner.Token;
    public string? RefreshToken => _inner.RefreshToken;
    public AuthUserDto? User => _inner.User;
    public UserContext? Context => _inner.Context;
    public bool IsAuthenticated => _inner.IsAuthenticated;
    public event Action? Changed;

    public void SetSession(LoginResponse response)
    {
        _inner.SetSession(response);
        Persist();
    }

    public void SetContext(UserContext? context)
    {
        _inner.SetContext(context);
        Persist();
    }

    public void ClearNeedsPasswordChange()
    {
        _inner.ClearNeedsPasswordChange();
        Persist();
    }

    public void Clear()
    {
        _inner.Clear();
        if (File.Exists(_path)) File.Delete(_path);
    }

    private void Load()
    {
        if (!File.Exists(_path)) return;
        try
        {
            var raw = File.ReadAllBytes(_path);
            var json = TryUnprotectSession(raw);
            var data = System.Text.Json.JsonSerializer.Deserialize<PersistedSession>(json);
            if (data?.Token is { Length: > 0 })
            {
                _inner.SetSession(new LoginResponse
                {
                    Token = data.Token,
                    RefreshToken = data.RefreshToken,
                    User = data.User,
                });
                if (data.Context != null) _inner.SetContext(data.Context);
            }
        }
        catch (Exception ex)
        {
            // corrupt session file — start clean
            AppLog.Warn("Auth", "Arquivo de sessão ilegível; iniciando sem sessão", ex);
        }
    }

    private void Persist()
    {
        var data = new PersistedSession
        {
            Token = Token,
            RefreshToken = RefreshToken,
            User = User,
            Context = Context,
        };
        var json = System.Text.Json.JsonSerializer.Serialize(data);
        var protectedBytes = System.Security.Cryptography.ProtectedData.Protect(
            System.Text.Encoding.UTF8.GetBytes(json),
            optionalEntropy: null,
            scope: System.Security.Cryptography.DataProtectionScope.CurrentUser);
        File.WriteAllBytes(_path, protectedBytes);
    }

    private static string TryUnprotectSession(byte[] raw)
    {
        try
        {
            var unprotected = System.Security.Cryptography.ProtectedData.Unprotect(
                raw,
                optionalEntropy: null,
                scope: System.Security.Cryptography.DataProtectionScope.CurrentUser);
            return System.Text.Encoding.UTF8.GetString(unprotected);
        }
        catch (System.Security.Cryptography.CryptographicException)
        {
            // Migra sessão antiga em plaintext
            return System.Text.Encoding.UTF8.GetString(raw);
        }
    }

    private sealed class PersistedSession
    {
        public string? Token { get; set; }
        public string? RefreshToken { get; set; }
        public AuthUserDto? User { get; set; }
        public UserContext? Context { get; set; }
    }
}

public sealed class AuthService
{
    private readonly ConvexClient _client;
    private readonly ISessionStore _session;

    public AuthService(ConvexClient client, ISessionStore session)
    {
        _client = client;
        _session = session;
        _client.SetTokenProvider(() => _session.Token);
        _client.Unauthorized += () =>
        {
            _session.Clear();
            SessionExpired?.Invoke();
        };
        _client.SetRefreshHandler(RefreshTokenAsync);
    }

    /// <summary>
    /// Troca o refresh token por um novo par de tokens (o servidor rotaciona o refresh token).
    /// true = renovado; false = servidor recusou (sessão inválida); null = indeterminado (rede/5xx).
    /// </summary>
    internal async Task<bool?> RefreshTokenAsync(CancellationToken ct = default)
    {
        var refreshToken = _session.RefreshToken;
        if (string.IsNullOrWhiteSpace(refreshToken))
            return false;

        try
        {
            var response = await _client.PostJsonAsync<LoginResponse>("/auth/refresh", new { refreshToken }, ct)
                .ConfigureAwait(false);
            if (response == null || string.IsNullOrWhiteSpace(response.Token))
                return false;

            // A resposta do refresh não traz o usuário: preserva o atual.
            _session.SetSession(new LoginResponse
            {
                Token = response.Token,
                RefreshToken = string.IsNullOrWhiteSpace(response.RefreshToken) ? refreshToken : response.RefreshToken,
                User = _session.User,
            });
            _client.SetAuth(response.Token);
            return true;
        }
        catch (ConvexApiException ex) when (ex.StatusCode is 400 or 401 or 403)
        {
            AppLog.Warn("Auth", $"Refresh recusado ({ex.StatusCode})", ex);
            return false;
        }
        catch (Exception ex)
        {
            AppLog.Warn("Auth", "Refresh indeterminado (rede ou servidor)", ex);
            return null;
        }
    }

    public ISessionStore Session => _session;

    /// <summary>O servidor recusou a sessão (já limpa). Pode disparar fora da thread de UI.</summary>
    public event Action? SessionExpired;

    public async Task<LoginResponse> LoginAsync(string login, string password, CancellationToken ct = default)
    {
        var response = await _client.PostJsonAsync<LoginResponse>("/auth/login", new LoginRequest
        {
            Login = login.Trim().ToLowerInvariant(),
            Password = password,
        }, ct).ConfigureAwait(false);

        if (response == null || string.IsNullOrWhiteSpace(response.Token))
        {
            var msg = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(
                response?.Error ?? response?.Code,
                401);
            throw new ConvexApiException(msg, 401);
        }

        _session.SetSession(response);
        _client.SetAuth(response.Token);
        await RefreshContextAsync(ct).ConfigureAwait(false);
        return response;
    }

    /// <summary>Envia código de recuperação (6 dígitos) por e-mail. Resposta do servidor é genérica.</summary>
    public async Task RequestPasswordResetAsync(string email, CancellationToken ct = default)
    {
        await _client.PostJsonAsync<object>("/auth/forgot-password", new
        {
            email = email.Trim().ToLowerInvariant(),
        }, ct).ConfigureAwait(false);
    }

    public async Task ResetPasswordAsync(string email, string code, string newPassword, CancellationToken ct = default)
    {
        await _client.PostJsonAsync<object>("/auth/reset-password", new
        {
            email = email.Trim().ToLowerInvariant(),
            code = code.Trim(),
            newPassword,
        }, ct).ConfigureAwait(false);
    }

    public async Task ChangePasswordAsync(string currentPassword, string newPassword, CancellationToken ct = default)
    {
        if (!_session.IsAuthenticated)
            throw new ConvexApiException("Não autenticado.", 401);

        _client.SetAuth(_session.Token);
        await _client.PostJsonAsync<object>("/auth/change-password", new
        {
            currentPassword,
            newPassword,
        }, ct).ConfigureAwait(false);

        _session.ClearNeedsPasswordChange();
    }

    public async Task<UserContext?> RefreshContextAsync(CancellationToken ct = default)
    {
        if (!_session.IsAuthenticated) return null;
        _client.SetAuth(_session.Token);
        var ctx = await _client.QueryAsync<UserContext>("grill:getUserContext", new { }, ct)
            .ConfigureAwait(false);
        if (!string.IsNullOrWhiteSpace(ctx?.OrgSlug))
        {
            _client.SetOrgSlug(ctx.OrgSlug);
        }
        else if (!string.IsNullOrWhiteSpace(ctx?.Organization?.Slug))
        {
            _client.SetOrgSlug(ctx.Organization.Slug);
        }
        _session.SetContext(ctx);
        return ctx;
    }

    public void Logout()
    {
        _session.Clear();
        _client.SetAuth(null);
    }

    public async Task TryRestoreAsync(CancellationToken ct = default)
    {
        if (!_session.IsAuthenticated) return;
        _client.SetAuth(_session.Token);
        try
        {
            await RefreshContextAsync(ct).ConfigureAwait(false);
        }
        catch (ConvexApiException ex) when (ex.StatusCode == 401)
        {
            AppLog.Warn("Auth", "Sessão salva não é mais válida; voltando ao login", ex);
            Logout();
        }
        catch (Exception ex)
        {
            // Sem rede ou servidor fora: mantém a sessão salva para o PDV abrir offline.
            AppLog.Warn("Auth", "Não foi possível validar a sessão; seguindo offline", ex);
        }
    }
}
