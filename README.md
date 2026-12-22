# Power BI Service Discovery

A collection of PowerShell scripts for local assessment and discovery of a Power BI Service tenant. The scripts export inventories and metadata to CSV or JSON. They do not create, modify, or delete reports or workspaces, and they do not deploy content.

## Examples

### Architecture

![Logical architecture for collecting Power BI tenant data](Images/Logical_Architecture.png)

### Power BI Model

![Example Power BI Desktop data model built from the collected data](Images/Power_BI_Data_Model.png)

### Reports Examples

![Tenant inventory and workspace analysis dashboard](Images/Screenshot%202026-12-22%20151849.png)

![User principal distribution by domain](Images/Screenshot%202026-12-22%20152908.png)

![Distribution of activity events by action](Images/Screenshot%202026-12-22%20152929.png)

![Activity event counts by action](Images/Screenshot%202026-12-22%20152943.png)

## Power BI objects

| Object | Description | Collected by |
| --- | --- | --- |
| **Workspace** | A container for organizing Power BI content and collaboration. | [01_workspaces.ps1](./01_workspaces.ps1) |
| **Users and groups** | Principals assigned access to workspaces. Script `06` does not expand Entra ID group membership. | [02_users.ps1](./02_users.ps1), [06_groups.ps1](./06_groups.ps1) |
| **Report** | Interactive content with pages and visualizations; typically uses a semantic model. | [03_reports.ps1](./03_reports.ps1) |
| **Semantic model (dataset)** | The data model queried by reports. These scripts retain the historical `Dataset` terminology used by the APIs and cmdlets. | [04_datasets.ps1](./04_datasets.ps1) |
| **Datasource** | Connection information used by a semantic model or dataflow, such as connection type and details. It may reveal server, database, or URL names. | [05_datasets_datasources.ps1](./05_datasets_datasources.ps1), [10_dataflows_datasources.ps1](./10_dataflows_datasources.ps1) |
| **App** | A package of content published from a workspace and distributed to recipients. It is distinct from workspace membership. | [07_apps.ps1](./07_apps.ps1) |
| **Dashboard** | A single-page canvas made up of tiles; it is different from a multi-page report. | [08_dashboards.ps1](./08_dashboards.ps1) |
| **Dataflow** | A Power Query data-preparation and transformation asset in the service, potentially used by semantic models. | [09_dataflows.ps1](./09_dataflows.ps1) |
| **Activity events** | Tenant audit and activity events, including actions, users, and timestamps. The API limits the query window to the most recent 28 days. | [11_activity_events.ps1](./11_activity_events.ps1) |
| **Global scan** | Metadata about workspaces and artifacts, including lineage, datasources, and artifact users. It does not request semantic model schemas or expressions. | [99_GlobalScan.ps1](./99_GlobalScan.ps1) |

## Scripts and execution flow

[00_main_DownloadObjects_Tenant_PBI.ps1](./00_main_DownloadObjects_Tenant_PBI.ps1) is the orchestrator. It opens an interactive session, runs the standard scripts `01`–`10` in sequence, and closes the session even if an error occurs.

Scripts `11` and `99` are optional:

- `11` splits activity-event collection into daily UTC requests and saves each day's events as a JSON file.
- `99` submits workspaces in batches of up to 100, polls the asynchronous job status, and saves the result as JSON.

Scripts [05_datasets_datasources.ps1](./05_datasets_datasources.ps1), [06_groups.ps1](./06_groups.ps1), and [10_dataflows_datasources.ps1](./10_dataflows_datasources.ps1) read the respective output from scripts `04`, `02`, and `09`. The main script runs them in the required order.

## PowerShell versions and modules

The main script requires **`MicrosoftPowerBIMgmt` version 1.3.84 or later** and checks the version before starting.

The cmdlets used by the scripts are provided by these modules included in the `MicrosoftPowerBIMgmt` package:

| Module | Required version | Cmdlets used |
| --- | --- | --- |
| `MicrosoftPowerBIMgmt.Profile` | `>= 1.3.84` | `Connect-PowerBIServiceAccount`, `Disconnect-PowerBIServiceAccount`, `Invoke-PowerBIRestMethod` |
| `MicrosoftPowerBIMgmt.Workspaces` | `>= 1.3.84` | `Get-PowerBIWorkspace` |
| `MicrosoftPowerBIMgmt.Reports` | `>= 1.3.84` | `Get-PowerBIReport` |
| `MicrosoftPowerBIMgmt.Data` | `>= 1.3.84` | `Get-PowerBIDataset`, `Get-PowerBIDatasource` |
| `MicrosoftPowerBIMgmt.Admin` | `>= 1.3.84` | `Get-PowerBIActivityEvent` |

Install for the current user:

```powershell
Install-Module -Name MicrosoftPowerBIMgmt -MinimumVersion 1.3.84 -Scope CurrentUser
```

Update the module:

```powershell
Update-Module -Name MicrosoftPowerBIMgmt
```

List installed versions:

```powershell
Get-Module -ListAvailable -Name MicrosoftPowerBIMgmt* |
    Sort-Object Name, Version -Descending |
    Select-Object Name, Version
```

The package also includes other modules, such as `MicrosoftPowerBIMgmt.Capacities`, which these scripts do not use directly.

Supported environments: Windows PowerShell 5.1 and PowerShell 7.

The main script checks the module version. Individual scripts require the module to be installed and an existing authenticated Power BI session.

## Permissions and authentication

The main script signs in interactively with `Connect-PowerBIServiceAccount`. Individual scripts require an existing session authenticated with the same cmdlet.

Calls using `Scope Organization` require a Power BI tenant administrator. Administrative APIs also require the permissions and tenant settings applicable to each endpoint. The main script supports interactive user authentication. The metadata scan also accepts service-principal authentication, but this repository does not configure that mode.

## Running the scripts

Run the standard collection. Results are saved under the fixed `Output` folder next to the scripts:

```powershell
.\00_main_DownloadObjects_Tenant_PBI.ps1
```

Include activity events and the global scan:

```powershell
.\00_main_DownloadObjects_Tenant_PBI.ps1 -IncludeActivityEvents -IncludeGlobalScan
```

Individual scripts run in an authenticated session and write to the same fixed `Output` folder. The output folder cannot be configured through script parameters. Scripts `05`, `06`, and `10` read the results from scripts `04`, `02`, and `09`, respectively.

## Folder structure

Local input and output data are kept separate from the scripts:

```text
Input/                               # Reserved for local input files
└── .gitkeep                         # Current scripts do not require files in this folder

Output/                              # Generated results are ignored by Git
└── Run_<timestamp>_<id>/            # A new folder for each main-script run
    ├── 01_workspaces/
    ├── 02_users/
    ├── 03_reports/
    ├── 04_datasets/
    ├── 05_datasets_datasources/
    ├── 06_groups/
    ├── 07_apps/
    ├── 08_dashboards/
    ├── 09_dataflows/
    ├── 10_dataflows_datasources/
    ├── 11_activity_events/          # If requested
    └── 99_GlobalScan/               # If requested
```

The main script always uses `Output` next to the scripts and creates a `Run_<timestamp>_<id>` subfolder for each run. Individual scripts write directly to their numbered subfolders under `Output`. `Input/` is reserved for local input files; the current scripts do not read files from this folder.

The [.gitignore](./.gitignore) rules preserve the `Input/.gitkeep` and `Output/.gitkeep` placeholders, and exclude local input files, generated results under `Output/`, and log files.
