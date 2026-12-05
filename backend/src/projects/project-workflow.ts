import { BadRequestException } from '@nestjs/common';
import { ProjectStatus } from '@prisma/client';

/** Allowed project status changes. Keys are the current status. */
export const PROJECT_TRANSITIONS: Record<ProjectStatus, ProjectStatus[]> = {
  PLANNED: [ProjectStatus.ONGOING, ProjectStatus.ON_HOLD],
  ONGOING: [ProjectStatus.ON_HOLD, ProjectStatus.COMPLETED],
  ON_HOLD: [ProjectStatus.ONGOING, ProjectStatus.PLANNED],
  COMPLETED: [ProjectStatus.ONGOING, ProjectStatus.CLOSED],
  CLOSED: [ProjectStatus.ARCHIVED],
  ARCHIVED: [],
};

export function canTransition(from: ProjectStatus, to: ProjectStatus) {
  return PROJECT_TRANSITIONS[from].includes(to);
}

export function assertTransition(from: ProjectStatus, to: ProjectStatus) {
  if (!canTransition(from, to)) {
    throw new BadRequestException(`Cannot change project status from ${from} to ${to}`);
  }
}

/** Requirements that must be met before a completed project can be closed. */
export function closeBlockers(input: {
  status: ProjectStatus;
  openSnags: number;
  hasCompletionCertificate: boolean;
  completionVerified: boolean;
}): string[] {
  const blockers: string[] = [];
  if (input.status !== ProjectStatus.COMPLETED) blockers.push('Project must be marked completed first');
  if (input.openSnags > 0) blockers.push(`${input.openSnags} snag item(s) are still open`);
  if (!input.hasCompletionCertificate) blockers.push('Signed completion certificate is not uploaded');
  if (!input.completionVerified) blockers.push('Completion has not been verified');
  return blockers;
}

/** Builds the next project code, e.g. PRJ-2026-0007. */
export function nextProjectCode(year: number, lastCode: string | null): string {
  const prefix = `PRJ-${year}-`;
  let n = 0;
  if (lastCode && lastCode.startsWith(prefix)) n = parseInt(lastCode.slice(prefix.length), 10) || 0;
  return `${prefix}${String(n + 1).padStart(4, '0')}`;
}
