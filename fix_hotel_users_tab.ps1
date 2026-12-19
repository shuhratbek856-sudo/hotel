$ErrorActionPreference = 'Stop'

# Run from: C:\Users\user\projects\hotel
$root = (Get-Location).Path
$viewsPath = Join-Path $root 'main\views.py'
$urlsPath = Join-Path $root 'hotel\urls.py'
$sidebarPath = Join-Path $root 'main\templates\admin_base.html'
$bookingsPath = Join-Path $root 'main\templates\admin_korish.html'
$usersPath = Join-Path $root 'main\templates\admin_userlar.html'
$userFormPath = Join-Path $root 'main\templates\admin_user_form.html'

$required = @($viewsPath, $urlsPath, $sidebarPath, $bookingsPath, $usersPath)
$missing = @($required | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
if ($missing.Count -gt 0) {
    throw "Quyidagi fayllar topilmadi:`n$($missing -join "`n")`nSkriptni hotel loyiha papkasidan ishga tushiring."
}

$views = [System.IO.File]::ReadAllText($viewsPath)
$urls = [System.IO.File]::ReadAllText($urlsPath)
$sidebar = [System.IO.File]::ReadAllText($sidebarPath)

# Check expected project structure before creating backups or changing files.
foreach ($name in @('user_auth', 'user_logout', 'admin_korish', 'admin_qoshish', 'admin_userlar', 'admin_tolovlar')) {
    if ($views -notmatch "(?m)^def $name\(") {
        throw "views.py ichida def $name(...) topilmadi. Hech narsa o'zgartirilmadi."
    }
}
if ($urls -notmatch "name='admin_userlar'") {
    throw "urls.py ichida admin_userlar URL topilmadi. Hech narsa o'zgartirilmadi."
}
if ($sidebar -notmatch "url 'admin_userlar'") {
    throw "admin_base.html ichida Foydalanuvchilar sidebar havolasi topilmadi. Hech narsa o'zgartirilmadi."
}

# Create timestamped backups.
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
foreach ($file in $required) {
    Copy-Item -LiteralPath $file -Destination "$file.backup_$stamp"
    Write-Host "Backup: $file.backup_$stamp" -ForegroundColor DarkGray
}
if (Test-Path -LiteralPath $userFormPath) {
    Copy-Item -LiteralPath $userFormPath -Destination "$userFormPath.backup_$stamp"
    Write-Host "Backup: $userFormPath.backup_$stamp" -ForegroundColor DarkGray
}

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

function Replace-Block {
    param(
        [string]$Text,
        [string]$Pattern,
        [string]$Replacement,
        [string]$Description
    )
    $regex = [System.Text.RegularExpressions.Regex]::new($Pattern)
    $matches = $regex.Matches($Text)
    if ($matches.Count -ne 1) {
        throw "$Description qismini aniq topib almashtirib bo'lmadi ($($matches.Count) ta moslik). Backup nusxalar saqlandi."
    }
    return $regex.Replace($Text, $Replacement, 1)
}

# Make admin login use Django authentication. The old admin/admin shortcut did not create a login session.
$newAuth = @'
def user_auth(req):
    if req.method == "POST":
        user_name = (req.POST.get("user_name") or "").strip()
        parol = req.POST.get("parol") or ""

        user = authenticate(req, username=user_name, password=parol)
        if user is not None:
            login(req, user)
            if user.is_staff:
                return redirect("admin_korish")
            return redirect("dashboard")

        messages.error(req, "Login yoki parol xato!")
        return redirect("user_login_ui")

    return render(req, "user_login_form.html")


'@
$views = Replace-Block $views '(?ms)^def user_auth\(req\):.*?(?=^def user_logout\(req\):)' $newAuth 'user_auth'

# Import Django's staff-only view decorator.
if ($views -notmatch '(?m)^from django\.contrib\.admin\.views\.decorators import staff_member_required\s*$') {
    $importMarker = 'from django.contrib.auth.decorators import login_required'
    if (-not $views.Contains($importMarker)) {
        throw 'login_required importi topilmadi; staff_member_required importini xavfsiz qo''shib bo''lmadi.'
    }
    $views = $views.Replace($importMarker, $importMarker + "`r`nfrom django.contrib.admin.views.decorators import staff_member_required")
}

# Bookings page: no user statistics, no user list, only booking management.
$newAdminBookingsView = @'
@staff_member_required(login_url="user_login_ui")
def admin_korish(req):
    bronlar = []
    for b in Booking.objects.all().order_by("-pk"):
        bronlar.append({
            "id": b.pk,
            "user": b.user,
            "room": b.room,
            "kishilik": XONA_KISHILIK.get(b.room, "2 kishi"),
            "date": b.date,
            "paid": b.paid,
        })
    return render(req, "admin_korish.html", {"bronlar": bronlar})


'@
$views = Replace-Block $views '(?ms)^def admin_korish\(req\):.*?(?=^def admin_qoshish\(req\):)' $newAdminBookingsView 'admin_korish'

# Users page: one row per account, with statistics and booking count.
$newUserViews = @'
@staff_member_required(login_url="user_login_ui")
def admin_userlar(req):
    userlar = User.objects.filter(is_active=True).order_by("pk")
    foydalanuvchilar = []

    for user in userlar:
        bronlar_soni = Booking.objects.filter(user=user).count()
        if user.is_superuser:
            rol = "Superadmin"
        elif user.is_staff:
            rol = "Admin"
        else:
            rol = "Foydalanuvchi"

        foydalanuvchilar.append({
            "id": user.pk,
            "username": user.username,
            "ism": user.first_name,
            "email": user.email,
            "bronlar_soni": bronlar_soni,
            "has_bookings": bronlar_soni > 0,
            "rol": rol,
            "is_staff": user.is_staff,
            "is_superuser": user.is_superuser,
        })

    return render(req, "admin_userlar.html", {
        "foydalanuvchilar": foydalanuvchilar,
        "stats": {
            "jami_userlar": userlar.count(),
            "oddiy_userlar": userlar.filter(is_staff=False).count(),
            "adminlar": userlar.filter(is_staff=True).count(),
            "jami_bronlar": Booking.objects.count(),
        },
    })


@staff_member_required(login_url="user_login_ui")
def admin_user_tahrirlash(req, user_id):
    target = get_object_or_404(User, pk=user_id)

    if target.is_superuser and not req.user.is_superuser:
        messages.error(req, "Superadmin hisobini faqat superadmin tahrirlashi mumkin.")
        return redirect("admin_userlar")
    if target.is_staff and not req.user.is_superuser and target.pk != req.user.pk:
        messages.error(req, "Boshqa admin hisobini faqat superadmin tahrirlashi mumkin.")
        return redirect("admin_userlar")

    if req.method == "POST":
        username = (req.POST.get("username") or "").strip()
        first_name = (req.POST.get("first_name") or "").strip()
        email = (req.POST.get("email") or "").strip()

        if not username:
            messages.error(req, "Username bo'sh bo'lishi mumkin emas.")
        elif User.objects.filter(username=username).exclude(pk=target.pk).exists():
            messages.error(req, "Bu username boshqa foydalanuvchida mavjud.")
        elif email and User.objects.filter(email=email).exclude(pk=target.pk).exists():
            messages.error(req, "Bu email boshqa foydalanuvchida mavjud.")
        else:
            target.username = username
            target.first_name = first_name
            target.email = email
            target.save(update_fields=["username", "first_name", "email"])
            messages.success(req, "Foydalanuvchi ma'lumotlari yangilandi.")
            return redirect("admin_userlar")

    return render(req, "admin_user_form.html", {"target": target})


@staff_member_required(login_url="user_login_ui")
def admin_user_ochirish(req, user_id):
    if req.method != "POST":
        return redirect("admin_userlar")

    target = get_object_or_404(User, pk=user_id)

    if target.pk == req.user.pk:
        messages.error(req, "O'zingizning admin hisobingizni o'chira olmaysiz.")
    elif target.is_superuser:
        messages.error(req, "Superadmin hisobini bu sahifadan o'chirib bo'lmaydi.")
    elif target.is_staff and not req.user.is_superuser:
        messages.error(req, "Admin hisobini faqat superadmin o'chirishi mumkin.")
    else:
        # Akkauntni o'chirish o'rniga faolsizlantiramiz: bron tarixi saqlanadi.
        new_username = f"deleted_user_{target.pk}"
        suffix = 1
        while User.objects.filter(username=new_username).exclude(pk=target.pk).exists():
            new_username = f"deleted_user_{target.pk}_{suffix}"
            suffix += 1

        target.username = new_username
        target.first_name = ""
        target.email = ""
        target.is_active = False
        target.set_unusable_password()
        target.save(update_fields=["username", "first_name", "email", "is_active", "password"])
        messages.success(req, "Foydalanuvchi o'chirildi: akkaunt faolsizlantirildi, bron tarixi saqlandi.")

    return redirect("admin_userlar")


'@
$views = Replace-Block $views '(?ms)^def admin_userlar\(req\):.*?(?=^def admin_tolovlar\(req\):)' $newUserViews 'admin_userlar va user tahrirlash/o''chirish viewlari'

# Add staff-only access to the remaining admin endpoints.
$adminFunctions = @(
    'admin_qoshish',
    'admin_tahrirlash',
    'admin_ochirish',
    'admin_tolovlar',
    'admin_xona_qoshish',
    'admin_xonalar',
    'admin_xona_ochirish'
)
$decorator = '@staff_member_required(login_url="user_login_ui")'
foreach ($name in $adminFunctions) {
    $pattern = [regex]::new("(?m)^def $name\(")
    $match = $pattern.Match($views)
    if (-not $match.Success) {
        throw "Admin view topilmadi: $name. Backup nusxalar saqlandi."
    }
    $before = $views.Substring(0, $match.Index).TrimEnd()
    if (-not $before.EndsWith($decorator)) {
        $views = $views.Insert($match.Index, $decorator + "`r`n")
    }
}

# Reorder sidebar: Foydalanuvchilar must be the first tab after the logo.
$userLinkPattern = '(?m)^\s*<a href="\{% url ''admin_userlar'' %\}"[^\r\n]*</a>\s*\r?\n'
$logoPattern = '(?m)^\s*<a href="\{% url ''landingpage'' %\}" class="logo">[^\r\n]*</a>\s*\r?\n'
$userLinkMatch = [regex]::Match($sidebar, $userLinkPattern)
$logoMatch = [regex]::Match($sidebar, $logoPattern)
if (-not $userLinkMatch.Success -or -not $logoMatch.Success) {
    throw 'Sidebar havolalarini qayta tartiblash uchun aniq HTML qatorlari topilmadi. Backup nusxalar saqlandi.'
}
$userLink = $userLinkMatch.Value.Trim()
$sidebar = $sidebar.Remove($userLinkMatch.Index, $userLinkMatch.Length)
$logoMatch = [regex]::Match($sidebar, $logoPattern)
$sidebar = $sidebar.Insert($logoMatch.Index + $logoMatch.Length, "    $userLink`r`n")

# Add edit/delete URLs if they are not present yet.
if ($urls -notmatch "name='admin_user_tahrirlash'") {
    $line = "    path('admin-userlar/', admin_userlar, name='admin_userlar'),"
    if (-not $urls.Contains($line)) {
        throw 'admin_userlar URL qatori topilmadi. Yangi URL lar qo''shilmadi.'
    }
    $addition = $line + "`r`n    path('admin-user-tahrirlash/<int:user_id>/', admin_user_tahrirlash, name='admin_user_tahrirlash'),`r`n    path('admin-user-ochirish/<int:user_id>/', admin_user_ochirish, name='admin_user_ochirish'),"
    $urls = $urls.Replace($line, $addition)
}

$newBookingsHtml = @'
{% extends "admin_base.html" %}
{% block title %}Admin Panel — Bronlar{% endblock %}
{% block content %}
<h1>Bronlar boshqaruvi</h1>
<p class="sub">Barcha bronlar va ularning to'lov holati.</p>

<div class="actions" style="margin-bottom:20px;">
    <a href="{% url 'admin_qoshish' %}" class="btn">+ Yangi bron</a>
    <a href="{% url 'admin_tolovlar' %}" class="btn btn-outline">To'lovlar</a>
</div>

<div class="card" style="overflow-x:auto;">
    <table>
        <tr>
            <th>ID</th><th>Foydalanuvchi</th><th>Xona</th><th>Kishilik</th><th>Sana</th><th>To'lov</th><th>Amal</th>
        </tr>
        {% for b in bronlar %}
        <tr>
            <td>#{{ b.id }}</td>
            <td>{{ b.user.username }}</td>
            <td>{{ b.room }}</td>
            <td>{{ b.kishilik }}</td>
            <td>{{ b.date }}</td>
            <td>
                {% if b.paid %}
                    <span class="badge badge-paid">To'langan</span>
                {% else %}
                    <span class="badge badge-unpaid">To'lanmagan</span>
                {% endif %}
            </td>
            <td>
                <a href="{% url 'admin_tahrirlash' b.id %}" class="btn btn-outline btn-sm">Tahrirlash</a>
                <form method="post" action="{% url 'admin_ochirish' b.id %}" style="display:inline;">
                    {% csrf_token %}
                    <button type="submit" class="btn btn-danger btn-sm" onclick="return confirm('Bronni o\'chirishni tasdiqlaysizmi?')">O'chirish</button>
                </form>
            </td>
        </tr>
        {% empty %}
        <tr><td colspan="7">Hozircha bronlar yo'q.</td></tr>
        {% endfor %}
    </table>
</div>
{% endblock %}
'@

$newUsersHtml = @'
{% extends "admin_base.html" %}
{% block title %}Foydalanuvchilar | HOTEL Admin{% endblock %}

{% block extra_css %}
.user-stats { display:grid; grid-template-columns:repeat(4,minmax(0,1fr)); gap:14px; margin:22px 0; }
.user-stat { background:#fff; border:1px solid var(--line); border-radius:14px; padding:18px; }
.user-stat span { display:block; color:var(--muted); font-size:11px; text-transform:uppercase; letter-spacing:.07em; }
.user-stat strong { display:block; margin-top:8px; font-family:var(--serif); font-size:30px; font-weight:400; }
.user-actions { display:flex; align-items:center; gap:7px; flex-wrap:wrap; }
.user-delete-form { display:inline; margin:0; }
.btn:disabled { opacity:.45; cursor:not-allowed; }
@media(max-width:900px) { .user-stats { grid-template-columns:repeat(2,minmax(0,1fr)); } }
@media(max-width:480px) { .user-stats { gap:8px; } .user-stat { padding:13px; } }
{% endblock %}

{% block content %}
<h1>Foydalanuvchilar</h1>
<p class="sub">Ro'yxatdan o'tgan foydalanuvchilar, rollar va bronlar statistikasi.</p>

{% if messages %}
    {% for message in messages %}
        <div class="card" style="padding:12px 16px;">{{ message }}</div>
    {% endfor %}
{% endif %}

<div class="user-stats">
    <div class="user-stat"><span>Jami foydalanuvchilar</span><strong>{{ stats.jami_userlar }}</strong></div>
    <div class="user-stat"><span>Oddiy foydalanuvchilar</span><strong>{{ stats.oddiy_userlar }}</strong></div>
    <div class="user-stat"><span>Adminlar</span><strong>{{ stats.adminlar }}</strong></div>
    <div class="user-stat"><span>Jami bronlar</span><strong>{{ stats.jami_bronlar }}</strong></div>
</div>

<div class="card" style="overflow-x:auto;">
    <h2>Foydalanuvchilar ro'yxati</h2>
    <table>
        <tr>
            <th>ID</th><th>Username</th><th>Ism</th><th>Email</th><th>Bronlar soni</th><th>Rol</th><th>Amallar</th>
        </tr>
        {% for u in foydalanuvchilar %}
        <tr>
            <td>#{{ u.id }}</td>
            <td>{{ u.username }}</td>
            <td>{{ u.ism|default:"—" }}</td>
            <td>{{ u.email|default:"—" }}</td>
            <td>{{ u.bronlar_soni }}</td>
            <td>{{ u.rol }}</td>
            <td>
                <div class="user-actions">
                    <a href="{% url 'admin_user_tahrirlash' u.id %}" class="btn btn-outline btn-sm">Tahrirlash</a>
                    {% if u.is_staff or u.is_superuser %}
                        <button type="button" class="btn btn-danger btn-sm" disabled>Admin hisobi</button>
                    {% else %}
                        <form method="post" action="{% url 'admin_user_ochirish' u.id %}" class="user-delete-form" onsubmit="return confirm('Foydalanuvchi akkauntini faolsizlantirib, ro\'yxatdan olib tashlashni tasdiqlaysizmi? Bron tarixi saqlanadi.');">
                            {% csrf_token %}
                            <button type="submit" class="btn btn-danger btn-sm">O'chirish</button>
                        </form>
                    {% endif %}
                </div>
            </td>
        </tr>
        {% empty %}
        <tr><td colspan="7">Hozircha foydalanuvchilar yo'q.</td></tr>
        {% endfor %}
    </table>
    <p style="margin-top:14px;color:var(--muted);font-size:12px;">O'chirishda akkaunt faolsizlantiriladi va shaxsiy ma'lumotlar anonimlashtiriladi; bronlar tarixi saqlanadi.</p>
</div>
{% endblock %}
'@

$newUserFormHtml = @'
{% extends "admin_base.html" %}
{% block title %}Foydalanuvchini tahrirlash | HOTEL Admin{% endblock %}
{% block content %}
<h1>Foydalanuvchini tahrirlash</h1>
<p class="sub">Hisob ma'lumotlarini yangilang. Rol va parol bu sahifada o'zgartirilmaydi.</p>

{% if messages %}
    {% for message in messages %}
        <div class="card" style="padding:12px 16px;">{{ message }}</div>
    {% endfor %}
{% endif %}

<div class="card" style="max-width:620px;">
    <form method="post">
        {% csrf_token %}
        <div class="form-field">
            <label for="username">Username</label>
            <input id="username" name="username" type="text" value="{{ target.username }}" required maxlength="150">
        </div>
        <div class="form-field">
            <label for="first_name">Ism</label>
            <input id="first_name" name="first_name" type="text" value="{{ target.first_name }}" maxlength="150">
        </div>
        <div class="form-field">
            <label for="email">Email</label>
            <input id="email" name="email" type="email" value="{{ target.email }}">
        </div>
        <div class="actions">
            <button class="btn" type="submit">Saqlash</button>
            <a href="{% url 'admin_userlar' %}" class="btn btn-outline">Bekor qilish</a>
        </div>
    </form>
</div>
{% endblock %}
'@

[System.IO.File]::WriteAllText($viewsPath, $views, $utf8NoBom)
[System.IO.File]::WriteAllText($urlsPath, $urls, $utf8NoBom)
[System.IO.File]::WriteAllText($sidebarPath, $sidebar, $utf8NoBom)
[System.IO.File]::WriteAllText($bookingsPath, $newBookingsHtml, $utf8NoBom)
[System.IO.File]::WriteAllText($usersPath, $newUsersHtml, $utf8NoBom)
[System.IO.File]::WriteAllText($userFormPath, $newUserFormHtml, $utf8NoBom)

Write-Host ''
Write-Host 'MUVAFFAQIYATLI YAKUNLANDI!' -ForegroundColor Green
Write-Host 'Yangilangan fayllar:' -ForegroundColor Cyan
Write-Host ' - main\views.py'
Write-Host ' - hotel\urls.py'
Write-Host ' - main\templates\admin_base.html'
Write-Host ' - main\templates\admin_korish.html'
Write-Host ' - main\templates\admin_userlar.html'
Write-Host ' - main\templates\admin_user_form.html (yangi)'
Write-Host "Backup nusxalar: *.backup_$stamp" -ForegroundColor DarkGray
Write-Host ''
Write-Host 'DIQQAT: Eski admin/admin bypass olib tashlandi. Endi Django is_staff superuser/admin hisobi kerak.' -ForegroundColor Yellow
Write-Host 'Avval python manage.py check bajaring.' -ForegroundColor Yellow
