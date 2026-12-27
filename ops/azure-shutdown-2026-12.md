# Azure shutdown, December 2026

UAT and production were shut down on 2026-12-26 and 2026-12-27. The app was paused for a redesign
and the environments were using up the nonprofit credit. The project owner approved the deletion.
It was carried out with [`scripts/shutdown-azure.sh`](../scripts/shutdown-azure.sh), and the result
was then checked against Azure.

## What was deleted

In both environments: the Postgres server, the Redis instance, and the nightly backup and
expired-data clean-up jobs. In the shared group: the image registry `veervratacr` with every image.

## What was kept, and why

| Kept                                                               | Why                                                                                                              |
| ------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------- |
| Resource groups `veervrat-uat`, `veervrat-prod`, `veervrat-shared` | They hold everything below                                                                                       |
| Container Apps environments and stopped apps                       | The public DNS records point at them. Deleting them would mean asking Jnana Prabodhini's IT team for new records |
| Key Vaults                                                         | App secrets and the backup encryption keys                                                                       |
| Upload storage                                                     | 18 images on UAT and 1 on production. **They are in no backup**; Azure holds the only copy                       |
| Backup storage                                                     | The final dumps and earlier nightly dumps                                                                        |
| Terraform state, deployment identities, cost guard                 | Needed to rebuild                                                                                                |

By November 2026 figures, what remains costs about ₹15 a month, down from about ₹9,250.

## Where the final backup is

Encrypted dumps of both databases, taken after the apps went offline and test-restored:

- the Google Drive of the shared Veervrat account, in the folder "Azure final backup 2026-12", as
  `veervrat-final-backup-2026-12.zip`
- each environment's Azure backup storage account
- the maintainer's computer

SHA-256 of the zip: `6b07ad89413f71acf92d32cc76b6b7e9b77af083ee0eb6b559acb6badfc1befa`

Each environment has its own encryption key. Both keys are in the Veervrat Bitwarden account and
neither is in the zip. Restore steps are in
[DEPLOYMENT.md](../DEPLOYMENT.md#restoring-from-an-off-site-dump). The dumps contain personal data,
so keep every copy private.

The built-in content (virtues, weaknesses, sentences and so on) matched the repository's seed data
in both environments. Only what people created depends on the backup.

## Before bringing anything back

- **Do not run Terraform against UAT or production, or enable the `CD` or `Production release`
  workflow, unless paid services should be recreated.** Terraform still describes everything that
  was deleted and would create it again.
- The registry is defined in `infra/terraform/envs/shared`. It must exist, with images built, before
  either environment can start.
- Recreated databases are empty. Restoring a dump into a new Azure server has not been rehearsed;
  only local restores have.
- Agree a purpose, monthly cost, owner and end date first. Postgres and Redis cost the same whether
  or not anyone uses the app.
- The nonprofit credit ends on 2027-08-14. Charges after that go to the card on the account.
