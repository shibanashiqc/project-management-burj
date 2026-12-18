import { BadRequestException } from '@nestjs/common';
import { ProjectStatus } from '@prisma/client';
import { assertTransition, canTransition, closeBlockers, nextProjectCode } from './project-workflow';

describe('project workflow', () => {
  it('allows the normal lifecycle', () => {
    expect(canTransition('PLANNED', 'ONGOING')).toBe(true);
    expect(canTransition('ONGOING', 'COMPLETED')).toBe(true);
    expect(canTransition('COMPLETED', 'CLOSED')).toBe(true);
    expect(canTransition('CLOSED', 'ARCHIVED')).toBe(true);
  });

  it('blocks skipping steps and reopening archives', () => {
    expect(canTransition('PLANNED', 'COMPLETED')).toBe(false);
    expect(canTransition('PLANNED', 'CLOSED')).toBe(false);
    expect(canTransition('ARCHIVED', 'ONGOING')).toBe(false);
    expect(() => assertTransition('ONGOING', 'CLOSED')).toThrow(BadRequestException);
  });

  it('lists every reason a project cannot be closed', () => {
    expect(closeBlockers({ status: ProjectStatus.ONGOING, openSnags: 2, hasCompletionCertificate: false, completionVerified: false })).toHaveLength(4);
    expect(closeBlockers({ status: ProjectStatus.COMPLETED, openSnags: 0, hasCompletionCertificate: true, completionVerified: true })).toEqual([]);
  });

  it('generates sequential project codes per year', () => {
    expect(nextProjectCode(2026, null)).toBe('PRJ-2026-0001');
    expect(nextProjectCode(2026, 'PRJ-2026-0041')).toBe('PRJ-2026-0042');
    expect(nextProjectCode(2027, 'PRJ-2026-0041')).toBe('PRJ-2027-0001');
  });
});
