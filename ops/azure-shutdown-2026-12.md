# Azure shutdown, December 2026

UAT and production were shut down on 2026-12-26 and 2026-12-27, because the app was paused for a
redesign and the environments were using up the nonprofit credit. The rest of the old setup was
then cleared on 2026-12-27 for a fresh start. The project owner approved each deletion, and the
results were checked against Azure.

The old environments cannot be restarted. A future deployment is a new build. The old app, its
Terraform and its workflows are no longer on `main`; the links below open them in its history.

## What was deleted

- **Shutdown**, with [`scripts/shutdown-azure.sh`](https://github.com/omchavan-jp/veervrat-app/blob/05fc49c9c9805ce0c531a6088cedfe031a0aef24/scripts/shutdown-azure.sh): in both
  environments the Postgres server, the Redis instance and the nightly backup and expired-data
  clean-up jobs, and the shared image registry `veervratacr` with every image.
- **Clear-out**, by name from an approved list of 28: the manual jobs, database alerts and their
  action groups, app identities, the three GitHub deployment identities, both Key Vaults, the upload
  and backup storage accounts, and the Terraform state storage `veervrattfstate`.

The Key Vaults can be recovered until 2027-03-27, and their names stay reserved until then unless
they are purged. The storage accounts cannot be recovered.

## What was kept, and why

| Kept                                                                      | Why                                                                                                                          |
| ------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| Container Apps environments, the four stopped apps and their certificates | The public DNS records point at the environments. Deleting them would mean asking Jnana Prabodhini's IT team for new records |
| Log stores `veervrat-uat-logs` and `veervrat-prod-logs`                   | The environments send logs to them                                                                                           |
| Cost guard, the `veervrat-monthly` budget and the custom role it uses     | Charges beyond the credit go to the card on the account                                                                      |

The apps only hold the web addresses: their images, secrets and identities are gone. These items
have no fixed monthly charge. Whether the certificates renew while the apps are off is not known.

## Where the backups are

Neither backup is in Azure any more.

| Backup                                                                                      | File                                | SHA-256                                                            | Location                                                                                                |
| ------------------------------------------------------------------------------------------- | ----------------------------------- | ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------- |
| Encrypted dumps of both databases, taken after the apps went offline and test-restored      | `veervrat-final-backup-2026-12.zip` | `6b07ad89413f71acf92d32cc76b6b7e9b77af083ee0eb6b559acb6badfc1befa` | Google Drive of the shared Veervrat account, folder "Azure final backup 2026-12"; maintainer's computer |
| All 19 uploaded files: 17 images and two content-editor wording files (English and Marathi) | `veervrat-uploads-2026-12.zip`      | `1f1f9700224f5e762d8123ebe5a326085783d22f60c02dffba74abbf5cbc45e8` | Maintainer's computer. Check the same Drive folder for a second copy                                    |

Each environment's dump has its own encryption key. Both keys are in the Veervrat Bitwarden account
and neither is in the zip. Restore steps are in
[DEPLOYMENT.md](https://github.com/omchavan-jp/veervrat-app/blob/05fc49c9c9805ce0c531a6088cedfe031a0aef24/DEPLOYMENT.md#restoring-from-an-off-site-dump). The uploads zip is **not
encrypted**. Both hold personal data, so keep every copy private.

The two wording files change the title, subtitle and back link of the Virtues page on UAT. Those
edits were never in the repository. The other built-in content (virtues, weaknesses, sentences and
so on) matched the repository's seed data in both environments.

## Before bringing anything back

- **Do not run the existing Terraform, or enable the `CD` or `Production release` workflow.** The
  Terraform state and deployment identities are gone, so neither works as it stands, and the code
  still describes the paid services that were deleted.
- New Terraform must import the kept items or leave them alone. Replacing a Container Apps
  environment changes its hostname and breaks the DNS records.
- Restoring a dump into a new Azure server has not been rehearsed; only local restores have.
- Agree a purpose, monthly cost, owner and end date first. Postgres and Redis cost the same whether
  or not anyone uses the app.
- The nonprofit credit ends on 2027-08-14. Charges after that go to the card on the account.
