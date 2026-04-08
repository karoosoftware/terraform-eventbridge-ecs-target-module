variable "enabled" {
  description = "Whether to create the EventBridge rule, Lambda targets, and invoke permissions."
  type        = bool
  default     = true
}

variable "rule_name" {
  description = "Name of the EventBridge rule."
  type        = string
}

variable "event_pattern" {
  description = "Event pattern object for an EventBridge rule. Exactly one of event_pattern or schedule_expression must be set."
  type        = any
  default     = null

  validation {
    condition     = !var.enabled || ((var.event_pattern == null) != (var.schedule_expression == null))
    error_message = "Exactly one of event_pattern or schedule_expression must be set when enabled is true."
  }
}

variable "schedule_expression" {
  description = "Schedule expression for a scheduled EventBridge rule, for example cron(...) or rate(...). Exactly one of event_pattern or schedule_expression must be set when enabled is true."
  type        = string
  default     = null
}

variable "ecs_targets" {
  description = "ECS targets for the EventBridge rule."
  type = list(object({
    name                = string
    cluster_arn         = string
    task_definition_arn = string
    task_count          = optional(number, 1)
    launch_type         = optional(string, "FARGATE")
    input               = optional(string)
    input_path          = optional(string)
    subnet_ids          = list(string)
    security_group_ids  = list(string)
    assign_public_ip    = optional(bool, false)
  }))

  validation {
    condition     = !var.enabled || length(var.ecs_targets) > 0
    error_message = "At least one ECS target must be provided when enabled is true."
  }

  validation {
    condition     = !var.enabled || length(distinct([for t in var.ecs_targets : t.name])) == length(var.ecs_targets)
    error_message = "Each ECS target name must be unique."
  }

  validation {
    condition = !var.enabled || alltrue([
      for t in var.ecs_targets :
      !(try(t.input, null) != null && try(t.input_path, null) != null)
    ])
    error_message = "An ECS target cannot set both input and input_path."
  }
}

variable "tags" {
  description = "Tags to apply to the EventBridge rule."
  type        = map(string)
  default     = {}
}

variable "eventbridge_role_name" {
  description = "Name of the IAM role assumed by EventBridge to run ECS tasks."
  type        = string
}

variable "eventbridge_policy_name" {
  description = "Name of the IAM policy attached to the EventBridge role."
  type        = string
}

variable "pass_role_arns" {
  description = "IAM role ARNs EventBridge is allowed to pass to ECS."
  type        = list(string)
}
