import 'package:json_annotation/json_annotation.dart';

part 'task_model.g.dart';

@JsonSerializable()
class Task {
  final String id;
  
  @JsonKey(name: 'user_id')
  final String userId;
  
  final String title;
  final String? description;
  
  @JsonKey(name: 'is_completed')
  final bool isCompleted;
  
  @JsonKey(name: 'due_date')
  final DateTime? dueDate;
  
  final String priority; // low, medium, high
  final String category; // work, personal, health, shopping, learning, other
  final List<String> tags;

  Task({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    this.isCompleted = false,
    this.dueDate,
    this.priority = 'medium',
    this.category = 'personal',
    this.tags = const [],
  });

  factory Task.fromJson(Map<String, dynamic> json) => _$TaskFromJson(json);
  Map<String, dynamic> toJson() => _$TaskToJson(this);
}

