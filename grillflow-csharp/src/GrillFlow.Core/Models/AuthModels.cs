using System.Text.Json.Serialization;
using GrillFlow.Core.Json;

namespace GrillFlow.Core.Models;

public sealed class LoginRequest
{
    [JsonPropertyName("login")]
    public string Login { get; set; } = "";

    [JsonPropertyName("password")]
    public string Password { get; set; } = "";
}

public sealed class LoginResponse
{
    [JsonPropertyName("token")]
    public string Token { get; set; } = "";

    [JsonPropertyName("refreshToken")]
    public string? RefreshToken { get; set; }

    [JsonPropertyName("expiresIn")]
    [JsonConverter(typeof(FlexibleStringConverter))]
    public string? ExpiresIn { get; set; }

    [JsonPropertyName("user")]
    public AuthUserDto? User { get; set; }

    [JsonPropertyName("error")]
    public string? Error { get; set; }

    [JsonPropertyName("code")]
    public string? Code { get; set; }
}

public sealed class AuthUserDto
{
    [JsonPropertyName("id")]
    [JsonConverter(typeof(FlexibleStringConverter))]
    public string? Id { get; set; }

    [JsonPropertyName("email")]
    public string Email { get; set; } = "";

    [JsonPropertyName("role")]
    public string? Role { get; set; }

    [JsonPropertyName("app")]
    public string? App { get; set; }

    [JsonPropertyName("needsPasswordChange")]
    public bool NeedsPasswordChange { get; set; }
}

public sealed class UserContext
{
    [JsonPropertyName("user")]
    public GrillUserInfo? User { get; set; }

    [JsonPropertyName("orgSlug")]
    public string? OrgSlug { get; set; }

    [JsonPropertyName("organization")]
    public OrganizationDto? Organization { get; set; }
}

public sealed class GrillUserInfo
{
    [JsonPropertyName("email")]
    public string Email { get; set; } = "";

    [JsonPropertyName("role")]
    public string? Role { get; set; }

    [JsonPropertyName("username")]
    public string? Username { get; set; }

    [JsonPropertyName("photoUrl")]
    public string? PhotoUrl { get; set; }

    /// <summary>Módulos liberados para o usuário; null = padrão do cargo.</summary>
    [JsonPropertyName("permissions")]
    public List<string>? Permissions { get; set; }

    [JsonPropertyName("grillOsPlan")]
    public string? GrillOsPlan { get; set; }

    [JsonPropertyName("grillOsPlanExpired")]
    public bool GrillOsPlanExpired { get; set; }
}

public sealed class OrganizationDto
{
    [JsonPropertyName("_id")]
    [JsonConverter(typeof(FlexibleStringConverter))]
    public string? Id { get; set; }

    [JsonPropertyName("name")]
    public string? Name { get; set; }

    [JsonPropertyName("slug")]
    public string? Slug { get; set; }
}

public sealed class UsernameCheckResult
{
    [JsonPropertyName("available")]
    public bool Available { get; set; }

    [JsonPropertyName("app")]
    public string? App { get; set; }

    [JsonPropertyName("product")]
    public string? Product { get; set; }

    [JsonPropertyName("suggestions")]
    public List<string> Suggestions { get; set; } = [];

    [JsonPropertyName("error")]
    public string? Error { get; set; }
}
