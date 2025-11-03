  import 'package:flutter/material.dart';
  import 'dart:async';
  import 'package:app_inka_taxi/pages/services/ride_services.dart';

  class RideStateService with ChangeNotifier {
    RideRequest? _currentRide;
    bool _isRideActive = false;
    bool _isPriceProposal = false;
    int _arrivalCountdown = 0;
    Timer? _countdownTimer;
    List<double> calculatedPrices = [];
    // Getters
    RideRequest? get currentRide => _currentRide;
    bool get isRideActive => _isRideActive;
    bool get isPriceProposal => _isPriceProposal;
    int get arrivalCountdown => _arrivalCountdown;

    void setCalculatedPrices(List<double> prices) {
      calculatedPrices = List.from(prices);
      notifyListeners();
    }
    // Setters
    void setCurrentRide(RideRequest? ride) {
      _currentRide = ride;
      _isRideActive = ride != null && ride.status != RideStatus.completed && ride.status != RideStatus.cancelled;

      // Si el viaje fue cancelado o completado, detener el countdown
      if (!_isRideActive) {
        _stopCountdown();
      }

      notifyListeners();
    }

    void setRideActive(bool active) {
      _isRideActive = active;
      if (!active) {
        _stopCountdown();
      }
      notifyListeners();
    }

    void setPriceProposal(bool isProposal) {
      _isPriceProposal = isProposal;
      notifyListeners();
    }

    void setArrivalCountdown(int seconds) {
      _arrivalCountdown = seconds;
      print('🔄 Countdown actualizado: $seconds segundos');
      notifyListeners();
    }

    // ✅ NUEVO MÉTODO: Iniciar countdown correctamente
    void startArrivalCountdown(int totalMinutes) {
      _stopCountdown(); // Detener cualquier timer existente

      // Convertir minutos a segundos
      _arrivalCountdown = totalMinutes * 60;
      print('🚀 Iniciando countdown: $_arrivalCountdown segundos ($totalMinutes minutos)');

      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_arrivalCountdown > 0) {
          _arrivalCountdown--;

          // Debug cada 30 segundos o cuando sea menor a 10
          if (_arrivalCountdown % 30 == 0 || _arrivalCountdown <= 10) {
            print('⏱️ Countdown: $_arrivalCountdown segundos restantes');
          }

          notifyListeners();
        } else {
          _stopCountdown();
          print('🏁 Countdown terminado - Conductor llegó');
          _handleDriverArrived();
        }
      });

      notifyListeners();
    }

    // ✅ NUEVO MÉTODO: Manejar llegada del conductor
    void _handleDriverArrived() {
      if (_currentRide != null && _currentRide!.status == RideStatus.accepted) {
        _currentRide = _currentRide!.copyWith(
          status: RideStatus.driver_arrived,
          driverArrivedAt: DateTime.now(),
        );
        notifyListeners();
      }
    }

    // ✅ NUEVO MÉTODO: Detener countdown de forma segura
    void _stopCountdown() {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }

    void cancelCountdown() {
      _stopCountdown();
      _arrivalCountdown = 0;
      notifyListeners();
    }

    void clearRide() {
      _currentRide = null;
      _isRideActive = false;
      _isPriceProposal = false;
      _stopCountdown();
      _arrivalCountdown = 0;
      notifyListeners();
    }

    void updateRideStatus(String status) {
      if (_currentRide != null) {
        _currentRide = _currentRide!.copyWith(status: status);
        _isRideActive = status != RideStatus.completed && status != RideStatus.cancelled;

        // Si el viaje es cancelado, detener el countdown
        if (!_isRideActive) {
          _stopCountdown();
        }

        notifyListeners();
      }
    }

    @override
    void dispose() {
      _stopCountdown();
      super.dispose();
    }
  }