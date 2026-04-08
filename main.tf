locals {
  ecs_targets_by_name = {
    for t in var.ecs_targets : t.name => t
  }

  task_definition_family_arns = distinct([
    for t in var.ecs_targets :
    "${replace(t.task_definition_arn, "/:[0-9]+$/", "")}:*"
  ])
}

resource "aws_cloudwatch_event_rule" "rule" {
  count = var.enabled ? 1 : 0

  name                = var.rule_name
  event_pattern       = var.event_pattern != null ? jsonencode(var.event_pattern) : null
  schedule_expression = var.schedule_expression
  tags                = var.tags
}

resource "aws_cloudwatch_event_target" "ecs_targets" {
  for_each = var.enabled ? local.ecs_targets_by_name : {}

  rule      = aws_cloudwatch_event_rule.rule[0].name
  target_id = each.key
  arn       = each.value.cluster_arn
  role_arn  = aws_iam_role.eventbridge_ecs_run_task[0].arn

  input      = try(each.value.input, null)
  input_path = try(each.value.input_path, null)

  ecs_target {
    task_definition_arn = each.value.task_definition_arn
    task_count          = each.value.task_count
    launch_type         = each.value.launch_type

    network_configuration {
      subnets          = each.value.subnet_ids
      security_groups  = each.value.security_group_ids
      assign_public_ip = each.value.assign_public_ip
    }
  }
}

data "aws_iam_policy_document" "eventbridge_assume_role" {
  statement {
    sid     = "AllowEventBridgeToAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eventbridge_ecs_run_task" {
  count = var.enabled ? 1 : 0

  name               = var.eventbridge_role_name
  assume_role_policy = data.aws_iam_policy_document.eventbridge_assume_role.json
  tags               = var.tags
}

data "aws_iam_policy_document" "eventbridge_ecs_run_task" {
  count = var.enabled ? 1 : 0

  statement {
    sid    = "AllowRunTask"
    effect = "Allow"
    actions = [
      "ecs:RunTask"
    ]
    resources = local.task_definition_family_arns
  }

  statement {
    sid    = "AllowPassRoles"
    effect = "Allow"
    actions = [
      "iam:PassRole"
    ]
    resources = var.pass_role_arns
  }
}

resource "aws_iam_policy" "eventbridge_ecs_run_task" {
  count = var.enabled ? 1 : 0

  name   = var.eventbridge_policy_name
  policy = data.aws_iam_policy_document.eventbridge_ecs_run_task[0].json
  tags   = var.tags
}

resource "aws_iam_role_policy_attachment" "eventbridge_ecs_run_task" {
  count = var.enabled ? 1 : 0

  role       = aws_iam_role.eventbridge_ecs_run_task[0].name
  policy_arn = aws_iam_policy.eventbridge_ecs_run_task[0].arn
}