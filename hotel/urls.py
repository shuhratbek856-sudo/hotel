from django.contrib import admin
from django.urls import path
from django.conf import settings
from django.conf.urls.static import static
from main.views import *

urlpatterns = [
    path('admin/', admin.site.urls),

    path('', landing_page, name='landingpage'),
    path('rooms/', rooms_page, name='rooms'),
    path('room/<int:room_id>/', room_detail_page, name='room_detail'),
    path('room/<int:room_id>/book/', book_room, name='book_room'),
    path('experiences/', experiences_page, name='experiences'),
    path('gallery/', gallery_page, name='gallery'),
    path('about/', about_page, name='about'),
    path('offers/', offers_page, name='offers'),
    path('contact/', contact_page, name='contact'),
    path('booking/', booking_page, name='booking'),
    path('booking/confirmation/', booking_confirmation_page, name='booking_confirmation'),

    path('signup/', user_ui, name='user_ui'),
    path('signin/', user_login_ui, name='user_login_ui'),
    path('saqlash/', user_saqalsh, name='user_saqalsh'),
    path('auth/', user_auth, name='user_auth'),
    path('logout/', user_logout, name='user_logout'),

    path('dashboard/', dashboard, name='dashboard'),
    path('my-bookings/', my_bookings, name='my_bookings'),
    path('payments/', payments, name='payments'),
    path('pay/<int:booking_id>/', pay_booking, name='pay_booking'),
    path('delete-booking/<int:booking_id>/', delete_booking, name='delete_booking'),
    path('profile/', profile, name='profile'),

    path('admin-korish/', admin_korish, name='admin_korish'),
    path('admin-qoshish/', admin_qoshish, name='admin_qoshish'),
    path('admin-tahrirlash/<int:booking_id>/', admin_tahrirlash, name='admin_tahrirlash'),
    path('admin-ochirish/<int:booking_id>/', admin_ochirish, name='admin_ochirish'),
    path('admin-userlar/', admin_userlar, name='admin_userlar'),
    path('admin-user-tahrirlash/<int:user_id>/', admin_user_tahrirlash, name='admin_user_tahrirlash'),
    path('admin-user-ochirish/<int:user_id>/', admin_user_ochirish, name='admin_user_ochirish'),
    path('admin-tolovlar/', admin_tolovlar, name='admin_tolovlar'),
    path('admin-xonalar/', admin_xonalar, name='admin_xonalar'),
    path('admin-xona-qoshish/', admin_xona_qoshish, name='admin_xona_qoshish'),
    path('admin-xona-ochirish/<int:room_id>/', admin_xona_ochirish, name='admin_xona_ochirish'),
] + static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
