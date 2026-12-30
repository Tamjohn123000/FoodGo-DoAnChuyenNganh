using System.Text;
using DatDoAnAPI.Controllers;
using DatDoAnAPI.Data;
using DatDoAnAPI.Services;
using DatDoAnAPI.Services.ThanhToan;
using FirebaseAdmin;
using Google.Apis.Auth.OAuth2;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.FileProviders;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;

var builder = WebApplication.CreateBuilder(args);

LuuTruHoSoService.KhoiTaoGocUngDung(builder.Environment.ContentRootPath);

builder.Services.Configure<ForwardedHeadersOptions>(options =>
{
    options.ForwardedHeaders =
        ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
    options.KnownNetworks.Clear();
    options.KnownProxies.Clear();
});

// ==========================================
// 1. DATABASE SQL SERVER
// ==========================================

var connectionString =
    builder.Configuration.GetConnectionString("DatDoAn");

if (string.IsNullOrWhiteSpace(connectionString))
{
    throw new InvalidOperationException(
        "Chua cau hinh ConnectionStrings:DatDoAn."
    );
}

builder.Services.AddDbContext<DatDoAnDbContext>(options =>
    options.UseSqlServer(connectionString)
);

// ==========================================
// 2. JWT AUTHENTICATION
// ==========================================

var jwtKey = builder.Configuration["Jwt:Key"];
var jwtIssuer = builder.Configuration["Jwt:Issuer"];
var jwtAudience = builder.Configuration["Jwt:Audience"];

if (string.IsNullOrWhiteSpace(jwtKey) ||
    string.IsNullOrWhiteSpace(jwtIssuer) ||
    string.IsNullOrWhiteSpace(jwtAudience))
{
    throw new InvalidOperationException(
        "Thieu cau hinh JWT trong User Secrets."
    );
}

var signingKey = new SymmetricSecurityKey(
    Encoding.UTF8.GetBytes(jwtKey)
);

builder.Services
    .AddAuthentication(options =>
    {
        options.DefaultAuthenticateScheme =
            JwtBearerDefaults.AuthenticationScheme;

        options.DefaultChallengeScheme =
            JwtBearerDefaults.AuthenticationScheme;
    })
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;

        options.TokenValidationParameters =
            new TokenValidationParameters
            {
                ValidateIssuer = true,
                ValidIssuer = jwtIssuer,

                ValidateAudience = true,
                ValidAudience = jwtAudience,

                ValidateLifetime = true,

                ValidateIssuerSigningKey = true,
                IssuerSigningKey = signingKey,

                RoleClaimType = "role",
                NameClaimType = "sub",

                ClockSkew = TimeSpan.FromMinutes(1)
            };
    });

builder.Services.AddAuthorization();

// ==========================================
// 3. FIREBASE ADMIN SDK
// ==========================================

var firebaseProjectId =
    builder.Configuration["Firebase:ProjectId"];

var firebaseCredentialPath =
    builder.Configuration["Firebase:CredentialPath"];

if (!string.IsNullOrWhiteSpace(firebaseProjectId) &&
    !string.IsNullOrWhiteSpace(firebaseCredentialPath))
{
    var credentialFullPath =
        Path.IsPathRooted(firebaseCredentialPath)
            ? firebaseCredentialPath
            : Path.Combine(
                builder.Environment.ContentRootPath,
                firebaseCredentialPath
            );

    if (File.Exists(credentialFullPath))
    {
        if (FirebaseApp.DefaultInstance == null)
        {
            FirebaseApp.Create(new AppOptions
            {
                Credential = GoogleCredential.FromFile(
                    credentialFullPath
                ),
                ProjectId = firebaseProjectId
            });
        }
    }
    else
    {
        Console.WriteLine(
            $"[FoodGo] Canh bao: Khong tim thay file Firebase credential tai '{credentialFullPath}'. Dang nhap Google se tam thoi chua hoat dong."
        );
    }
}
else
{
    Console.WriteLine(
        "[FoodGo] Canh bao: Chua cau hinh Firebase:ProjectId hoac Firebase:CredentialPath."
    );
}

// ==========================================
// 4. PAYMENT GATEWAYS
// ==========================================

builder.Services.Configure<ThanhToanOptions>(
    builder.Configuration.GetSection(
        ThanhToanOptions.SectionName
    )
);

builder.Services.AddHttpClient<MoMoGateway>();
builder.Services.AddHttpClient<ZaloPayGateway>();
builder.Services.AddHttpClient<VNPayGateway>();

builder.Services.AddScoped<IThanhToanGateway>(
    sp => sp.GetRequiredService<MoMoGateway>()
);

builder.Services.AddScoped<IThanhToanGateway>(
    sp => sp.GetRequiredService<ZaloPayGateway>()
);

builder.Services.AddScoped<IThanhToanGateway>(
    sp => sp.GetRequiredService<VNPayGateway>()
);

builder.Services.AddScoped<
    IThanhToanService,
    ThanhToanService
>();

// ==========================================
// 5. CONTROLLERS + SWAGGER
// ==========================================

builder.Services.AddScoped<DieuPhoiShipperService>();
builder.Services.AddHostedService<TuDongHuyDonQuaHanService>();

builder.Services.AddControllers();

builder.Services.AddEndpointsApiExplorer();

builder.Services.AddSwaggerGen(options =>
{
    options.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "FoodGo API",
        Version = "v1",
        Description = "Backend he thong FoodGo"
    });

    options.AddSecurityDefinition("Bearer",
        new OpenApiSecurityScheme
        {
            Description =
                "Nhap JWT theo dang: Bearer {token}",

            Name = "Authorization",
            In = ParameterLocation.Header,

            Type = SecuritySchemeType.Http,
            Scheme = "bearer",
            BearerFormat = "JWT"
        });

    options.AddSecurityRequirement(
        new OpenApiSecurityRequirement
        {
            {
                new OpenApiSecurityScheme
                {
                    Reference = new OpenApiReference
                    {
                        Type = ReferenceType.SecurityScheme,
                        Id = "Bearer"
                    }
                },
                Array.Empty<string>()
            }
        });
});

// ==========================================
// 6. BUILD APPLICATION
// ==========================================

var app = builder.Build();

app.UseForwardedHeaders();

if (app.Environment.IsDevelopment() ||
    app.Configuration.GetValue<bool>("Swagger:Enabled"))
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

if (!app.Environment.IsDevelopment())
{
    app.UseHttpsRedirection();
}

// ==========================================
// 7. PHỤC VỤ ẢNH MÓN ĂN & ẢNH GIAO HÀNG
// ==========================================

var duongDanThuMucAnh = LuuTruHoSoService.ChuanHoaThuMuc(
    app.Configuration["LuuTruAnhMonAn:ThuMuc"],
    Path.Combine("uploads", "mon-an")
);

Directory.CreateDirectory(duongDanThuMucAnh);

app.UseStaticFiles(new StaticFileOptions
{
    FileProvider = new PhysicalFileProvider(
        duongDanThuMucAnh
    ),

    RequestPath = "/uploads/mon-an"
});

var thuMucChaAnh = Directory.GetParent(
    duongDanThuMucAnh.TrimEnd('\\', '/')
)?.FullName;

var duongDanAnhGiaoHang = !string.IsNullOrWhiteSpace(thuMucChaAnh)
    ? Path.Combine(thuMucChaAnh, "giao-hang")
    : LuuTruHoSoService.ChuanHoaThuMuc(null, Path.Combine("uploads", "giao-hang"));

Directory.CreateDirectory(duongDanAnhGiaoHang);

app.UseStaticFiles(new StaticFileOptions
{
    FileProvider = new PhysicalFileProvider(
        duongDanAnhGiaoHang
    ),

    RequestPath = "/uploads/giao-hang"
});

// ==========================================
// 8. AUTHENTICATION + AUTHORIZATION
// ==========================================

app.UseAuthentication();
app.UseAuthorization();

// ==========================================
// 9. MAP CONTROLLERS & HEALTH CHECK
// ==========================================

app.MapGet("/", () => Results.Ok(new
{
    thanhCong = true,
    ungDung = "FoodGo API",
    trangThai = "DANG_HOAT_DONG",
    thoiGian = DateTime.Now
}));

app.MapControllers();

// Đảm bảo các cột mới trên DON_HANG / KHUYEN_MAI đã sẵn sàng trước khi nhận request hoặc chạy job nền.
using (var scope = app.Services.CreateScope())
{
    try
    {
        var db = scope.ServiceProvider.GetRequiredService<DatDoAnDbContext>();
        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);
        await HinhAnhMonAnHelper.DamBaoBangAsync(db);
    }
    catch (Exception ex)
    {
        Console.WriteLine($"[FoodGo] Khong the kiem tra schema khi khoi dong: {ex.GetBaseException().Message}");
    }
}

// ==========================================
// 10. RUN
// ==========================================

app.Run();
