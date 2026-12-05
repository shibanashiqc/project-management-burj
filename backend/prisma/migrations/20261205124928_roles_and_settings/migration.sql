-- AlterEnum
ALTER TYPE "Role" ADD VALUE 'ACCOUNTS';

-- CreateTable
CREATE TABLE "Setting" (
    "id" INTEGER NOT NULL DEFAULT 1,
    "companyName" TEXT NOT NULL DEFAULT 'Burj Sydney',
    "companyAddress" TEXT,
    "companyTrn" TEXT,
    "currency" TEXT NOT NULL DEFAULT 'AED',
    "vatRate" DECIMAL(5,2) NOT NULL DEFAULT 5,
    "startingSoonDays" INTEGER NOT NULL DEFAULT 3,
    "deadlineWarningDays" INTEGER NOT NULL DEFAULT 3,
    "invoicePendingDays" INTEGER NOT NULL DEFAULT 7,
    "paymentDueDays" INTEGER NOT NULL DEFAULT 3,
    "retentionWarningDays" INTEGER NOT NULL DEFAULT 14,
    "autoArchiveAfterDays" INTEGER NOT NULL DEFAULT 30,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Setting_pkey" PRIMARY KEY ("id")
);
