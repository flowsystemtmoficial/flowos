using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GrillFlow.Core.Api;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;

namespace GrillFlow.Core.Services;

/// <summary>
/// Permite entrar sem internet, com senha ou PIN, quem já entrou online neste computador.
/// Guarda, protegido por DPAPI, o hash PBKDF2 da senha e do PIN (nunca o valor) e uma cópia da sessão.
/// </summary>
public sealed class OfflineCredentialStore
{
    private const int Iterations = 100_000;
    private const int HashBytes = 32;
    private const int MaxFailures = 5;
    private static readonly TimeSpan LockDuration = TimeSpan.FromMinutes(5);
    private static readonly TimeSpan ValidFor = TimeSpan.FromDays(30);

    private readonly object _gate = new();
    private readonly string _path;
    private readonly Func<DateTimeOffset> _now;

    public OfflineCredentialStore(string? path = null, Func<DateTimeOffset>? clock = null)
    {
        _path = path ?? Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GrillFlow",
            "offline-logins.bin");
        _now = clock ?? (() => DateTimeOffset.UtcNow);
    }

    /// <summary>Chamado depois de um login online bem-sucedido. Um registro por usuário; o PIN é mantido.</summary>
    public void Remember(string login, string password, ISessionStore session)
    {
        if (session.User == null || string.IsNullOrWhiteSpace(session.Token)) return;
        lock (_gate)
        {
            var records = Load();
            var key = Normalize(login);
            var previous = records.Find(r => SameUser(r.User, session.User) && r.PinHash.Length > 0);
            records.RemoveAll(r => r.Login == key || SameUser(r.User, session.User));
            var record = new Record
            {
                Login = key,
                LastOnlineLogin = _now(),
                PinSalt = previous?.PinSalt ?? [],
                PinHash = previous?.PinHash ?? [],
            };
            SetPassword(record, password);
            CopySession(session, record);
            records.Add(record);
            Save(records);
        }
    }

    public static bool IsValidPin(string? pin) =>
        pin is { Length: >= 4 and <= 6 } && pin.All(char.IsAsciiDigit);

    /// <summary>Quem tem PIN neste computador, em ordem alfabética.</summary>
    public IReadOnlyList<PinOperator> ListOperators()
    {
        lock (_gate)
        {
            return Load()
                .Where(r => r.PinHash.Length > 0 && r.User != null)
                .Select(r => new PinOperator(
                    r.Login,
                    GrillAccess.FormatDisplayName(r.Context?.User?.Username ?? r.User!.Email, r.User!.Email),
                    r.Context?.User?.PhotoUrl))
                .OrderBy(o => o.Name, StringComparer.CurrentCultureIgnoreCase)
                .ToList();
        }
    }

    public bool HasPin(AuthUserDto? user)
    {
        if (user == null) return false;
        lock (_gate)
        {
            return Load().Exists(r => r.PinHash.Length > 0 && SameUser(r.User, user));
        }
    }

    /// <summary>Cria ou troca o PIN do usuário logado.</summary>
    public void SetPin(ISessionStore session, string pin)
    {
        if (!IsValidPin(pin)) throw new ArgumentException("O PIN precisa ter de 4 a 6 números.", nameof(pin));
        if (session.User == null || string.IsNullOrWhiteSpace(session.Token)) return;
        lock (_gate)
        {
            var records = Load();
            var record = records.Find(r => SameUser(r.User, session.User));
            if (record == null)
            {
                // Sessão aberta antes desta versão: ainda não há registro (nem senha offline).
                record = new Record { Login = Normalize(session.User.Email), LastOnlineLogin = _now() };
                records.Add(record);
            }
            CopySession(session, record);
            record.PinSalt = RandomNumberGenerator.GetBytes(16);
            record.PinHash = Hash(pin, record.PinSalt);
            record.PinFailures = 0;
            Save(records);
        }
    }

    /// <summary>
    /// Devolve a sessão do operador, ou null quando ele precisa entrar com a senha.
    /// PIN errado vira <see cref="ConvexApiException"/>; no quinto erro o PIN é apagado.
    /// </summary>
    public OfflineSession? VerifyPin(string login, string pin)
    {
        lock (_gate)
        {
            var records = Load();
            var record = records.Find(r => r.Login == Normalize(login));
            if (record?.User == null || record.PinHash.Length == 0 || record.User.NeedsPasswordChange) return null;
            if (_now() - record.LastOnlineLogin > ValidFor) return null;

            if (!CryptographicOperations.FixedTimeEquals(Hash(pin, record.PinSalt), record.PinHash))
            {
                var blocked = ++record.PinFailures >= MaxFailures;
                if (blocked)
                {
                    record.PinSalt = [];
                    record.PinHash = [];
                    record.PinFailures = 0;
                }
                Save(records);
                throw blocked
                    ? new ConvexApiException("PIN apagado após 5 erros. Entre com a senha.", 403)
                    : new ConvexApiException("PIN incorreto.", 401);
            }

            record.PinFailures = 0;
            Save(records);
            return ToSession(record);
        }
    }

    /// <summary>A sessão mudou enquanto o token era renovado: guarda o token novo no dono do antigo.</summary>
    public void ReplaceTokens(string oldRefreshToken, string token, string? refreshToken)
    {
        lock (_gate)
        {
            var records = Load();
            var matches = records.FindAll(r => r.RefreshToken == oldRefreshToken);
            if (matches.Count == 0) return;
            foreach (var record in matches)
            {
                record.Token = token;
                if (!string.IsNullOrWhiteSpace(refreshToken)) record.RefreshToken = refreshToken;
                record.LastOnlineLogin = _now();
            }
            Save(records);
        }
    }

    /// <summary>
    /// Devolve a sessão guardada, ou null quando este usuário não pode entrar offline aqui.
    /// Senha errada ou bloqueio por tentativas viram <see cref="ConvexApiException"/>.
    /// </summary>
    public OfflineSession? Verify(string login, string password)
    {
        lock (_gate)
        {
            var records = Load();
            var record = records.Find(r => IsLogin(r, Normalize(login)) && r.Hash.Length > 0);
            if (record?.User == null || record.User.NeedsPasswordChange) return null;
            var now = _now();
            if (now - record.LastOnlineLogin > ValidFor) return null;
            if (record.LockedUntil > now)
                throw new ConvexApiException("Muitas tentativas. Aguarde 5 minutos e tente de novo.", 429);

            if (!Matches(record, password))
            {
                if (++record.Failures >= MaxFailures)
                {
                    record.Failures = 0;
                    record.LockedUntil = now + LockDuration;
                }
                Save(records);
                throw new ConvexApiException("Usuário ou senha incorretos.", 401);
            }

            record.Failures = 0;
            record.LockedUntil = default;
            Save(records);
            return ToSession(record);
        }
    }

    /// <summary>
    /// Mantém os tokens e o contexto em dia (o refresh token muda a cada renovação). Só é chamado
    /// depois de uma resposta do servidor, então também renova o prazo de 30 dias.
    /// </summary>
    public void UpdateSession(ISessionStore session)
    {
        if (session.User == null || string.IsNullOrWhiteSpace(session.Token)) return;
        Mutate(session.User, record =>
        {
            CopySession(session, record);
            record.LastOnlineLogin = _now();
        });
    }

    public void UpdatePassword(ISessionStore session, string newPassword)
    {
        if (session.User == null) return;
        Mutate(session.User, record =>
        {
            SetPassword(record, newPassword);
            CopySession(session, record);
        });
    }

    /// <summary>O servidor encerrou a sessão deste usuário: ele não entra mais offline.</summary>
    public void Forget(AuthUserDto? user)
    {
        if (user == null) return;
        lock (_gate)
        {
            var records = Load();
            if (records.RemoveAll(r => SameUser(r.User, user)) > 0) Save(records);
        }
    }

    /// <summary>
    /// O servidor recusou o login. Só apaga se a senha recusada é a que valeria offline
    /// (senha trocada ou conta desativada); um erro de digitação não apaga nada.
    /// </summary>
    public void ForgetIfMatches(string login, string password)
    {
        lock (_gate)
        {
            var records = Load();
            var key = Normalize(login);
            if (records.RemoveAll(r => IsLogin(r, key) && Matches(r, password)) > 0) Save(records);
        }
    }

    public void ForgetLogin(string login)
    {
        lock (_gate)
        {
            var records = Load();
            var key = Normalize(login);
            if (records.RemoveAll(r => IsLogin(r, key)) > 0) Save(records);
        }
    }

    private void Mutate(AuthUserDto user, Action<Record> change)
    {
        lock (_gate)
        {
            var records = Load();
            var matches = records.FindAll(r => SameUser(r.User, user));
            if (matches.Count == 0) return;
            matches.ForEach(change);
            Save(records);
        }
    }

    private static string Normalize(string? login) => (login ?? "").Trim().ToLowerInvariant();

    private static bool IsLogin(Record record, string key) =>
        record.Login == key
        || Normalize(record.User?.Email) == key
        || Normalize(record.Context?.User?.Username) == key;

    private static OfflineSession ToSession(Record record) => new(
        new LoginResponse { Token = record.Token, RefreshToken = record.RefreshToken, User = record.User },
        record.Context);

    private static bool SameUser(AuthUserDto? a, AuthUserDto b)
    {
        if (a == null) return false;
        return !string.IsNullOrWhiteSpace(a.Id) && !string.IsNullOrWhiteSpace(b.Id)
            ? a.Id == b.Id
            : Normalize(a.Email) == Normalize(b.Email);
    }

    private static void CopySession(ISessionStore session, Record record)
    {
        record.Token = session.Token ?? "";
        record.RefreshToken = session.RefreshToken;
        record.User = session.User;
        if (session.Context != null) record.Context = session.Context;
    }

    private static void SetPassword(Record record, string password)
    {
        record.Salt = RandomNumberGenerator.GetBytes(16);
        record.Hash = Hash(password, record.Salt);
    }

    private static byte[] Hash(string password, byte[] salt) =>
        Rfc2898DeriveBytes.Pbkdf2(password, salt, Iterations, HashAlgorithmName.SHA256, HashBytes);

    private static bool Matches(Record record, string password) =>
        CryptographicOperations.FixedTimeEquals(Hash(password, record.Salt), record.Hash);

    private List<Record> Load()
    {
        try
        {
            if (!File.Exists(_path)) return [];
            var bytes = ProtectedData.Unprotect(File.ReadAllBytes(_path), null, DataProtectionScope.CurrentUser);
            return JsonSerializer.Deserialize<List<Record>>(Encoding.UTF8.GetString(bytes)) ?? [];
        }
        catch (Exception ex)
        {
            AppLog.Warn("Auth", "Logins offline ilegíveis; ignorando", ex);
            return [];
        }
    }

    private void Save(List<Record> records)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(_path))!);
            var bytes = ProtectedData.Protect(
                Encoding.UTF8.GetBytes(JsonSerializer.Serialize(records)), null, DataProtectionScope.CurrentUser);
            File.WriteAllBytes(_path, bytes);
        }
        catch (Exception ex)
        {
            AppLog.Warn("Auth", "Não foi possível salvar o login offline", ex);
        }
    }

    private sealed class Record
    {
        public string Login { get; set; } = "";
        public byte[] Salt { get; set; } = [];
        public byte[] Hash { get; set; } = [];
        public DateTimeOffset LastOnlineLogin { get; set; }
        public int Failures { get; set; }
        public byte[] PinSalt { get; set; } = [];
        public byte[] PinHash { get; set; } = [];
        public int PinFailures { get; set; }
        public DateTimeOffset LockedUntil { get; set; }
        public string Token { get; set; } = "";
        public string? RefreshToken { get; set; }
        public AuthUserDto? User { get; set; }
        public UserContext? Context { get; set; }
    }
}

public sealed record OfflineSession(LoginResponse Response, UserContext? Context);

/// <summary>Operador que pode entrar com PIN neste computador.</summary>
public sealed record PinOperator(string Login, string Name, string? PhotoUrl = null);
