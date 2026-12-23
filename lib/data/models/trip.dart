class TripModel {
  const TripModel({
    required this.id,
    required this.destinationCity,
    required this.packRegionId,
    required this.scheduledArrival,
    required this.packDownloaded,
    required this.lastUpdated,
  });

  final String id;
  final String destinationCity;
  final String packRegionId;
  final DateTime scheduledArrival;
  final bool packDownloaded;
  final DateTime lastUpdated;

  TripModel copyWith({bool? packDownloaded, DateTime? lastUpdated}) => TripModel(
        id: id,
        destinationCity: destinationCity,
        packRegionId: packRegionId,
        scheduledArrival: scheduledArrival,
        packDownloaded: packDownloaded ?? this.packDownloaded,
        lastUpdated: lastUpdated ?? this.lastUpdated,
      );
}
