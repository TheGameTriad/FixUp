enum UserRole { client, handyman, admin }

class UserSession {
  const UserSession({
    required this.id,
    required this.token,
    required this.role,
    required this.firstName,
    this.lastName = "",
  });

  final String id;
  final String token;
  final UserRole role;
  final String firstName;
  final String lastName;

  String get fullName => "$firstName $lastName".trim();
}

class JobRequest {
  const JobRequest({
    required this.id,
    required this.status,
    required this.job,
    this.address,
    this.aiCategory,
    this.aiSummary,
    this.aiAudio,
    this.clientId,
    this.handymanId,
    this.clientPhone,
    this.handymanPhone,
    this.acceptedPrice,
    this.acceptedTime,
    this.reviewedByClient = false,
    this.reviewedByHandyman = false,
  });

  final String id;
  final String status;
  final String job;
  final String? address;
  final String? aiCategory;
  final String? aiSummary;
  final String? aiAudio;
  final String? clientId;
  final String? handymanId;
  final String? clientPhone;
  final String? handymanPhone;
  final num? acceptedPrice;
  final String? acceptedTime;
  final bool reviewedByClient;
  final bool reviewedByHandyman;

  bool get isActive => status == "assigned";

  factory JobRequest.fromJson(Map<String, dynamic> json) {
    String? parseId(dynamic value) {
      if (value is String) return value;
      if (value is Map<String, dynamic>) return value["_id"]?.toString();
      return null;
    }

    return JobRequest(
      id: json["_id"]?.toString() ?? "",
      status: json["status"]?.toString() ?? "open",
      job: json["job"]?.toString() ?? "",
      address: json["address"]?.toString(),
      aiCategory: json["aiCategory"]?.toString(),
      aiSummary: json["aiSummary"]?.toString(),
      aiAudio: json["aiAudio"]?.toString(),
      clientId: parseId(json["client"]),
      handymanId: parseId(json["handyman"]),
      clientPhone: (json["client"] is Map<String, dynamic>) ? json["client"]["phoneNumber"]?.toString() : null,
      handymanPhone: (json["handyman"] is Map<String, dynamic>) ? json["handyman"]["phoneNumber"]?.toString() : null,
      acceptedPrice: (json["acceptedOffer"] is Map<String, dynamic>) ? json["acceptedOffer"]["price"] as num? : null,
      acceptedTime: (json["acceptedOffer"] is Map<String, dynamic>)
          ? json["acceptedOffer"]["estimatedTime"]?.toString()
          : null,
      reviewedByClient: json["reviewedByClient"] == true,
      reviewedByHandyman: json["reviewedByHandyman"] == true,
    );
  }
}

class Offer {
  const Offer({
    required this.id,
    required this.jobId,
    required this.handymanId,
    required this.price,
    required this.estimatedTime,
    required this.status,
    this.message = "",
    this.handymanName,
    this.jobTitle,
    this.jobStatus,
  });

  final String id;
  final String jobId;
  final String handymanId;
  final num price;
  final String estimatedTime;
  final String status;
  final String message;
  final String? handymanName;
  final String? jobTitle;
  final String? jobStatus;

  factory Offer.fromJson(Map<String, dynamic> json) {
    final dynamic handymanRaw = json["handymanId"];
    String id = handymanRaw is Map<String, dynamic>
        ? handymanRaw["_id"]?.toString() ?? ""
        : handymanRaw?.toString() ?? "";

    String? name;
    if (handymanRaw is Map<String, dynamic>) {
      final first = handymanRaw["firstName"]?.toString() ?? "";
      final last = handymanRaw["lastName"]?.toString() ?? "";
      name = "$first $last".trim();
    }

    return Offer(
      id: json["_id"]?.toString() ?? "",
      jobId: json["jobId"]?.toString() ?? "",
      handymanId: id,
      price: json["price"] ?? 0,
      estimatedTime: json["estimatedTime"]?.toString() ?? "",
      status: json["status"]?.toString() ?? "pending",
      message: json["message"]?.toString() ?? "",
      handymanName: name,
      jobTitle: (json["jobId"] is Map<String, dynamic>)
          ? ((json["jobId"]["aiSummary"] ?? json["jobId"]["job"])?.toString())
          : null,
      jobStatus: (json["jobId"] is Map<String, dynamic>)
          ? json["jobId"]["status"]?.toString()
          : null,
    );
  }
}

class Review {
  const Review({
    required this.id,
    required this.rating,
    required this.comment,
    required this.sender,
  });

  final String id;
  final num rating;
  final String comment;
  final String sender;

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      id: json["_id"]?.toString() ?? "",
      rating: json["rating"] ?? 0,
      comment: json["comment"]?.toString() ?? "",
      sender: json["sender"]?.toString() ?? "",
    );
  }
}

