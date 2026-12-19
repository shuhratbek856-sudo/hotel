from django.shortcuts import render, redirect, get_object_or_404
from django.contrib.auth.models import User
from django.contrib.auth import authenticate, login, logout
from django.contrib import messages
from django.contrib.auth.decorators import login_required
from django.contrib.admin.views.decorators import staff_member_required
from django.db.models import Count
from .models import Booking, Room


ROOMS = [
    {"id": 1, "name": "Standard Room", "image": "images/hotel-standard-room.png", "price": 100, "desc": "Qulay standart xona."},
    {"id": 2, "name": "Deluxe Room", "image": "images/hotel-deluxe-room.png", "price": 150, "desc": "Keng deluxe xona."},
    {"id": 3, "name": "Executive Suite", "image": "images/executive-hotel-suite.png", "price": 220, "desc": "Hashamatli lyuks."},
    {"id": 4, "name": "Family Room", "image": "images/hotel-family-room.png", "price": 180, "desc": "Oila uchun xona."},
    {"id": 5, "name": "Penthouse Suite", "image": "images/hotel-penthouse-suite.png", "price": 350, "desc": "Panorama lyuks."},
]

XONA_KISHILIK = {
    "Standard Room": "2 kishi",
    "Deluxe Room": "2 kishi",
    "Executive Suite": "4 kishi",
    "Family Room": "4 kishi",
    "Penthouse Suite": "4 kishi",
}


def landing_page(req):
    return render(req, "landing_page.html")


def rooms_page(req):
    return render(req, "rooms.html", {"rooms": ROOMS})


def experiences_page(req):
    return render(req, "experiences.html")


def gallery_page(req):
    return render(req, "gallery.html")


def about_page(req):
    return render(req, "about.html")


def offers_page(req):
    return render(req, "offers.html")


def contact_page(req):
    return render(req, "contact.html")


def booking_page(req):
    return render(req, "booking.html")


def booking_confirmation_page(req):
    return render(req, "booking_confirmation.html")


def user_ui(req):
    return render(req, "user_form.html")


def user_login_ui(req):
    return render(req, "user_login_form.html")


def user_saqalsh(req):
    if req.method == "POST":
        user_name = (req.POST.get("user_name") or "").strip()
        parol = req.POST.get("parol") or ""
        parol2 = req.POST.get("parol2") or ""
        ism = (req.POST.get("ism") or "").strip()
        email = (req.POST.get("email") or "").strip()

        if not user_name:
            messages.error(req, "Username kiritilishi shart.")
            return render(req, "user_form.html")
        if User.objects.filter(username=user_name).exists():
            messages.error(req, f"'{user_name}' username allaqachon mavjud. Boshqa username tanlang.")
            return render(req, "user_form.html")
        if not email or "@" not in email or not email.endswith("@gmail.com"):
            messages.error(req, "Email @gmail.com bilan tugashi shart.")
            return render(req, "user_form.html")
        if User.objects.filter(email=email).exists():
            messages.error(req, "Bu email allaqachon ro'yxatdan o'tgan.")
            return render(req, "user_form.html")
        if len(parol) < 6:
            messages.error(req, "Parol kamida 6 ta belgidan iborat bo'lishi kerak.")
            return render(req, "user_form.html")
        if parol != parol2:
            messages.error(req, "Parollar mos kelmadi.")
            return render(req, "user_form.html")
        oddiy = ["123456", "1234567", "12345678", "123456789", "password", "qwerty", "admin", "111111", "000000"]
        if parol.lower() in oddiy or (parol.isdigit() and len(set(parol)) == 1):
            messages.error(req, "Parol juda oddiy. Iltimos, harf va raqam aralash murakkabroq parol kiriting.")
            return render(req, "user_form.html")
        if parol.isdigit():
            messages.error(req, "Parolda kamida bitta harf bo'lishi kerak.")
            return render(req, "user_form.html")

        User.objects.create_user(
            username=user_name,
            password=parol,
            first_name=ism,
            email=email,
        )
        messages.success(req, "Ro'yxatdan o'tdingiz! Endi kiring.")
        return redirect("user_login_ui")
    return render(req, "user_form.html")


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

def user_logout(req):
    logout(req)
    return redirect("landingpage")


def dashboard(req):
    if not req.user.is_authenticated:
        return redirect("user_login_ui")
    return render(req, "dashboard.html", {"rooms": ROOMS})


def room_detail_page(req, room_id):
    if not req.user.is_authenticated:
        return redirect("user_login_ui")
    room = ROOMS[room_id - 1]
    return render(req, "room_detail.html", {"room": room})


def book_room(req, room_id):
    if not req.user.is_authenticated:
        return redirect("user_login_ui")
    if req.method == "POST":
        check_in = (req.POST.get("check_in") or "").strip()
        check_out = (req.POST.get("check_out") or "").strip()
        if not check_in or not check_out:
            return redirect("room_detail", room_id=room_id)
        room = ROOMS[room_id - 1]
        Booking.objects.create(
            user=req.user,
            room=room["name"],
            date=check_in,
            check_out=check_out,
            paid=False,
        )
        messages.success(req, "Bron yaratildi. Endi to'lovni amalga oshiring.")
        return redirect("payments")
    return redirect("dashboard")


def my_bookings(req):
    if not req.user.is_authenticated:
        return redirect("user_login_ui")
    bookings = []
    for b in Booking.objects.filter(user=req.user):
        room_id = 1
        price = 0
        for r in ROOMS:
            if r["name"] == b.room:
                room_id = r["id"]
                price = r["price"]
        bookings.append({
            "id": b.pk,
            "room": b.room,
            "date": b.date,
            "check_out": b.check_out,
            "room_id": room_id,
            "price": price,
            "paid": b.paid,
        })
    return render(req, "bookings.html", {"bookings": bookings})


@login_required
def payments(req):
    bookings = []
    for b in Booking.objects.filter(user=req.user):
        room_id = 1
        price = 0
        for r in ROOMS:
            if r["name"] == b.room:
                room_id = r["id"]
                price = r["price"]
        bookings.append({
            "id": b.pk,
            "room": b.room,
            "date": b.date,
            "check_out": b.check_out,
            "room_id": room_id,
            "price": price,
            "paid": b.paid,
        })
    return render(req, "payments.html", {"bookings": bookings})


def pay_booking(req, booking_id):
    if not req.user.is_authenticated:
        return redirect("user_login_ui")

    bron = get_object_or_404(Booking, pk=booking_id, user=req.user)

    if bron.paid:
        messages.info(req, "Bu bron uchun to'lov allaqachon qayd etilgan.")
        return redirect("payments")

    if req.method == "POST":
        # Haqiqiy provayder ulanmaguncha POST orqali bronni paid=True qilmaymiz.
        messages.error(
            req,
            "Haqiqiy to'lov tizimi hali ulanmagan. To'lov qabul qilinmadi; bron to'lanmagan holatda qoldi."
        )
        return redirect("payments")

    return render(req, "payment.html", {"bron": bron})

def delete_booking(req, booking_id):
    Booking.objects.get(id=booking_id).delete()
    return redirect("my_bookings")


def profile(req):
    if not req.user.is_authenticated:
        return redirect("user_login_ui")
    return render(req, "profile.html")


@staff_member_required(login_url="user_login_ui")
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

@staff_member_required(login_url="user_login_ui")
def admin_qoshish(req):
    if req.method == "POST":
        u = req.user if req.user.is_authenticated else User.objects.first()
        Booking.objects.create(
            user=u,
            room=req.POST.get("room"),
            date=req.POST.get("date"),
            check_out=req.POST.get("check_out") or None,
            paid=False,
        )
        return redirect("admin_korish")
    return render(req, "admin_form.html")


@staff_member_required(login_url="user_login_ui")
def admin_tahrirlash(req, booking_id):
    bron = Booking.objects.get(id=booking_id)
    if req.method == "POST":
        bron.room = req.POST.get("room")
        bron.date = req.POST.get("date")
        bron.save()
        return redirect("admin_korish")
    return render(req, "admin_form.html", {"bron": bron})


@staff_member_required(login_url="user_login_ui")
def admin_ochirish(req, booking_id):
    if req.method == "POST":
        get_object_or_404(Booking, pk=booking_id).delete()
    return redirect("admin_korish")

@staff_member_required(login_url="user_login_ui")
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

@staff_member_required(login_url="user_login_ui")
def admin_tolovlar(req):
    bronlar = []
    for b in Booking.objects.all():
        bronlar.append({
            "id": b.pk,
            "user": b.user,
            "room": b.room,
            "kishilik": XONA_KISHILIK.get(b.room, "2 kishi"),
            "date": b.date,
            "paid": b.paid,
        })
    return render(req, "admin_tolovlar.html", {"bronlar": bronlar})


@staff_member_required(login_url="user_login_ui")
def admin_xona_qoshish(req):
    if req.method == "POST":
        Room.objects.create(
            name=req.POST.get("name"),
            desc=req.POST.get("desc"),
            price=req.POST.get("price"),
            image=req.FILES.get("image"),
        )
        return redirect("admin_xonalar")
    return render(req, "admin_xona_qoshish.html")


@staff_member_required(login_url="user_login_ui")
def admin_xonalar(req):
    xonalar = Room.objects.all()
    return render(req, "admin_xonalar.html", {"xonalar": xonalar})


@staff_member_required(login_url="user_login_ui")
def admin_xona_ochirish(req, room_id):
    Room.objects.get(id=room_id).delete()
    return redirect("admin_xonalar")

