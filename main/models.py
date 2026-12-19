
from django.db import models
from django.contrib.auth.models import User


class Booking(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE)
    room = models.CharField(max_length=100)
    date = models.DateField()
    check_out = models.DateField(null=True, blank=True)
    paid = models.BooleanField(default=False)


class Room(models.Model):
    name = models.CharField(max_length=100)
    desc = models.TextField()
    price = models.IntegerField()
    image = models.ImageField(upload_to='images/')
