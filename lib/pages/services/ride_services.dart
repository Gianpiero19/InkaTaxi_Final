class RideStatus {
  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String driver_arrived = 'driver_arrived';
  static const String in_progress = 'in_progress';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';
}

class Driver {
  final String id;
  final String name;
  final String photoUrl;
  final String carModel;
  final String licensePlate;
  final double rating;
  final int completedRides;
  final String phoneNumber;
  final int estimatedArrival; // en minutos

  Driver({
    required this.id,
    required this.name,
    required this.photoUrl,
    required this.carModel,
    required this.licensePlate,
    required this.rating,
    required this.completedRides,
    required this.phoneNumber,
    required this.estimatedArrival,
  });

  Driver copyWith({
    String? id,
    String? name,
    String? photoUrl,
    String? carModel,
    String? licensePlate,
    double? rating,
    int? completedRides,
    String? phoneNumber,
    int? estimatedArrival,
  }) {
    return Driver(
      id: id ?? this.id,
      name: name ?? this.name,
      photoUrl: photoUrl ?? this.photoUrl,
      carModel: carModel ?? this.carModel,
      licensePlate: licensePlate ?? this.licensePlate,
      rating: rating ?? this.rating,
      completedRides: completedRides ?? this.completedRides,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      estimatedArrival: estimatedArrival ?? this.estimatedArrival,
    );
  }
}

class RideRequest {
  final String id;
  final String passengerId;
  final Driver? driver;
  final String origin;
  final String destination;
  final double distance;
  final String serviceType;
  final double price;
  final String status;
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? driverArrivedAt;
  final DateTime? rideStartedAt;
  final DateTime? completedAt;
  final bool isPriceProposal;

  RideRequest({
    required this.id,
    required this.passengerId,
    this.driver,
    required this.origin,
    required this.destination,
    required this.distance,
    required this.serviceType,
    required this.price,
    required this.status,
    required this.createdAt,
    this.acceptedAt,
    this.driverArrivedAt,
    this.rideStartedAt,
    this.completedAt,
    this.isPriceProposal = false,
  });

  RideRequest copyWith({
    String? id,
    String? passengerId,
    Driver? driver,
    String? origin,
    String? destination,
    double? distance,
    String? serviceType,
    double? price,
    String? status,
    DateTime? createdAt,
    DateTime? acceptedAt,
    DateTime? driverArrivedAt,
    DateTime? rideStartedAt,
    DateTime? completedAt,
    bool? isPriceProposal,
  }) {
    return RideRequest(
      id: id ?? this.id,
      passengerId: passengerId ?? this.passengerId,
      driver: driver ?? this.driver,
      origin: origin ?? this.origin,
      destination: destination ?? this.destination,
      distance: distance ?? this.distance,
      serviceType: serviceType ?? this.serviceType,
      price: price ?? this.price,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      driverArrivedAt: driverArrivedAt ?? this.driverArrivedAt,
      rideStartedAt: rideStartedAt ?? this.rideStartedAt,
      completedAt: completedAt ?? this.completedAt,
      isPriceProposal: isPriceProposal ?? this.isPriceProposal,
    );
  }
}