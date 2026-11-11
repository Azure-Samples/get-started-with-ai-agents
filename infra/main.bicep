targetScope = 'subscription'

@minLength(1)
@maxLength(64)
@description('Name of the the environment which is used to generate a short unique hash used in all resources.')
param environmentName string

@description('Location for all resources. The default builtin.violence continuous evaluator is supported only in East US 2, North Central US, France Central, Sweden Central, Switzerland West, Germany West Central, and Australia East. Evaluation runs fail in other regions.')
// Based on the model, creating an agent is not supported in all regions. 
// The combination of allowed and usageName below is for AZD to check AI model gpt-5-mini quota only for the allowed regions for creating an agent.
// If using different models, update the SKU,capacity depending on the model you use.
// https://learn.microsoft.com/azure/ai-services/agents/concepts/model-region-support
// @allowed([
//   'eastus'
//   'eastus2'
//   'swedencentral'
//   'westus'
//   'westus3'
// ])
// @metadata({
//   azd: {
//     type: 'location'
//     // quota-validation for ai models: gpt-5-mini
//     usageName: [
//       'OpenAI.GlobalStandard.gpt-5-mini,80'
//     ]
//   }
// })
param location string

@description('Use this parameter to use an existing AI project resource ID')
param azureExistingAIProjectResourceId string = ''
@description('The Azure resource group where new resources will be deployed')
param resourceGroupName string = ''
@description('The Microsoft Foundry Hub resource name. If ommited will be generated')
param aiProjectName string = ''
@description('The application insights resource name. If ommited will be generated')
param applicationInsightsName string = ''
@description('The AI Services resource name. If ommited will be generated')
param aiServicesName string = ''
@description('The Azure Search resource name. If ommited will be generated')
param searchServiceName string = ''
@description('The Azure Search SKU')
param searchServiceSku string = 'basic'
@description('The Azure Search connection name. If ommited will use a default value')
param searchConnectionName string = ''
@description('The search index name')
param aiSearchIndexName string = ''
@description('The Azure Storage Account resource name. If ommited will be generated')
param storageAccountName string = ''
@description('The Azure Storage Account SKU')
param storageAccountSku string = 'Standard_LRS'
@description('The log analytics workspace name. If ommited will be generated')
param logAnalyticsWorkspaceName string = ''
@description('Type of the user or app to assign application roles')
param principalTypeOverride string = 'User'
@description('The runner principal id')
param principalId string = ''
@description('Id of the user or app to assign application roles')
param principalIdOverride string = principalId

// Chat completion model
@description('Format of the chat model to deploy')
@allowed(['Microsoft', 'OpenAI'])
param agentModelFormat string = 'OpenAI'
@description('Name of agent to deploy')
param agentName string = 'agent-template-assistant'
@description('(Deprecated) ID of agent to deploy')
param aiAgentID string = ''
@description('ID of the existing agent')
param azureExistingAgentId string = ''
@description('Name of the chat model to deploy')
param agentModelName string = 'gpt-5-mini'
@description('Name of the model deployment')
param agentDeploymentName string = 'gpt-5-mini'

@description('Version of the chat model to deploy')
// See version availability in this table:
// https://learn.microsoft.com/azure/ai-services/openai/concepts/models#global-standard-model-availability
param agentModelVersion string = '2024-07-18'

@description('Sku of the chat deployment')
param agentDeploymentSku string = 'GlobalStandard'

@description('Capacity of the chat deployment')
// You can increase this, but capacity is limited per model/region, so you will get errors if you go over
// https://learn.microsoft.com/en-us/azure/ai-services/openai/quotas-limits
param agentDeploymentCapacity int = 30

// Embedding model
@description('Format of the embedding model to deploy')
@allowed(['Microsoft', 'OpenAI'])
param embedModelFormat string = 'OpenAI'

@description('Name of the embedding model to deploy')
param embedModelName string = 'text-embedding-3-small'
@description('Name of the embedding model deployment')
param embeddingDeploymentName string = 'text-embedding-3-small'
@description('Embedding model dimensionality')
param embeddingDeploymentDimensions string = '100'

@description('Version of the embedding model to deploy')
// See version availability in this table:
// https://learn.microsoft.com/azure/ai-services/openai/concepts/models#embeddings-models
param embedModelVersion string = '1'

@description('Sku of the embeddings model deployment')
param embedDeploymentSku string = 'Standard'

@description('Capacity of the embedding deployment')
// You can increase this, but capacity is limited per model/region, so you will get errors if you go over
// https://learn.microsoft.com/azure/ai-services/openai/quotas-limits
param embedDeploymentCapacity int = 30

param useApplicationInsights bool = true
@description('Do we want to use the Azure Storage Account')
param useStorageAccount bool = true
@description('Do we want to use the Azure AI Search')
param useSearchService bool = false
@description('The Function App name')
param functionAppName string = ''

@description('Do we want to use the Azure Monitor tracing')
param enableAzureMonitorTracing bool = false

@description('Do we want to use the Azure Monitor tracing for GenAI content recording')
param otelInstrumentationGenAICaptureMessageContent bool = false

param templateValidationMode bool = false

@description('Random seed to be used during generation of new resources suffixes.')
param seed string = newGuid()

param searchServiceEndpoint string = ''
param searchConnectionId string = ''

@description('The name of the blob container for document storage')
param blobContainerName string = 'documents'
@secure()
@description('Target URL for SharePoint connection')
param sharepointConnectionTarget string = ''
@secure()
@description('API key for Browser Automation connection')
param browserAutomationConnectionKey string = ''
@description('Target URL for Browser Automation connection')
param browserAutomationConnectionTarget string = ''
@secure()
@description('API key for OpenAPI connection')
param openApiConnectionKey string = ''
@secure()
@description('API key for Fabric connection')
param fabricConnectionWorkspaceId string = ''
@secure()
@description('Target URL for Fabric connection')
param fabricConnectionArtifactId string = ''
@secure()
@description('API key for MCP connection')
param mcpConnectionKey string = ''
@description('Target URL for A2A connection')
param a2aConnectionTarget string = ''

@description('Allowed domains for Bing Custom Search configuration')
param bingCustomSearchAllowedDomains string = '[]'

param alwaysReprovision bool = false

var abbrs = loadJsonContent('./abbreviations.json')

var resourceToken = templateValidationMode? toLower(uniqueString(subscription().id, environmentName, location, seed)) :  toLower(uniqueString(subscription().id, environmentName, location))

// Stable token that never depends on `seed` (and therefore never on `newGuid()`).
var resourceTokenStable = toLower(uniqueString(subscription().id, environmentName, location))

var tags = { 'azd-env-name': environmentName }

@description('Additional AI models to deploy as an array of objects with name, format, version, sku, and capacity')
param additionalAiModels string = '[]'

var tempAgentID = !empty(aiAgentID) ? aiAgentID : ''
var agentID = !empty(azureExistingAgentId) ? azureExistingAgentId : tempAgentID

var aiChatModel = [
  {
    name: agentDeploymentName
    model: {
      format: agentModelFormat
      name: agentModelName
      version: agentModelVersion
    }
    sku: {
      name: agentDeploymentSku
      capacity: agentDeploymentCapacity
    }
  }
]
var aiEmbeddingModel = [ 
  {
    name: embeddingDeploymentName
    model: {
      format: embedModelFormat
      name: embedModelName
      version: embedModelVersion
    }
    sku: {
      name: embedDeploymentSku
      capacity: embedDeploymentCapacity
    }
  }
]

// Transform additional models to deployment format
param additionalAiModelArray array = json(additionalAiModels)
var additionalModelsTransformed = [for model in additionalAiModelArray: {
  name: model.name
  model: {
    format: model.format
    name: model.name
    version: model.version
  }
  sku: {
    name: model.sku
    capacity: contains(model, 'capacity') ? model.capacity : 10
  }
}]

var aiDeployments = concat(
  aiChatModel,
  useSearchService ? aiEmbeddingModel : [],
  additionalModelsTransformed)


// Organize resources in a resource group
resource rg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: !empty(resourceGroupName) ? resourceGroupName : '${abbrs.resourcesResourceGroups}${environmentName}'
  location: location
  tags: tags
}

var logAnalyticsWorkspaceResolvedName = !useApplicationInsights
  ? ''
  : !empty(logAnalyticsWorkspaceName)
      ? logAnalyticsWorkspaceName
      : '${abbrs.operationalInsightsWorkspaces}${resourceToken}'

var resolvedSearchServiceName = !useSearchService || !useStorageAccount
  ? ''
  : !empty(searchServiceName) ? searchServiceName : '${abbrs.searchSearchServices}${resourceToken}'
 // Storage account name used when we need to reference an existing storage account (must be deterministic for Bicep diagnostics).
// Note: for normal deployments (templateValidationMode == false), resourceTokenStable == resourceToken.
// Function App always requires storage, so storage is created when useStorageAccount=true OR for Function App
var resolvedStorageAccountName = !empty(storageAccountName)
  ? storageAccountName
  : '${abbrs.storageStorageAccounts}${resourceTokenStable}' 

module ai 'core/host/ai-environment.bicep' = if (empty(azureExistingAIProjectResourceId) || alwaysReprovision) {
  name: 'ai'
  scope: rg
  params: {
    location: location
    tags: tags
    parentDeploymentName: deployment().name
    deploymentSeed: seed
    storageAccountName: resolvedStorageAccountName
    storageAccountSku: storageAccountSku
    aiServicesName: !empty(aiServicesName) ? aiServicesName : 'aoai-${resourceToken}'
    aiProjectName: !empty(aiProjectName) ? aiProjectName : 'proj-${resourceToken}'
    aiServiceModelDeployments: aiDeployments
    logAnalyticsName: logAnalyticsWorkspaceResolvedName
    applicationInsightsName: !useApplicationInsights
      ? ''
      : !empty(applicationInsightsName) ? applicationInsightsName : '${abbrs.insightsComponents}${resourceToken}'
    searchServiceName: resolvedSearchServiceName
    searchServiceSku: searchServiceSku
    appInsightConnectionName: 'appinsights-connection'
    aoaiConnectionName: 'aoai-connection'
    useStorageAccount: useStorageAccount
    sharepointConnectionTarget: sharepointConnectionTarget
    browserAutomationConnectionKey: browserAutomationConnectionKey
    browserAutomationConnectionTarget: browserAutomationConnectionTarget
    openApiConnectionKey: openApiConnectionKey
    fabricConnectionWorkspaceId: fabricConnectionWorkspaceId
    fabricConnectionArtifactId: fabricConnectionArtifactId
    mcpConnectionKey: mcpConnectionKey
    a2aConnectionTarget: a2aConnectionTarget
    allowedDomains: json(bingCustomSearchAllowedDomains)
  }
}

var searchServiceEndpointFromAIOutput = !useSearchService
  ? ''
  : empty(azureExistingAIProjectResourceId) ? ai!.outputs.searchServiceEndpoint : ''

var searchConnectionIdFromAIOutput = !useSearchService
  ? ''
  : empty(azureExistingAIProjectResourceId) ? ai!.outputs.searchConnectionId : ''

var searchServiceEndpoint_final = empty(searchServiceEndpoint) ? searchServiceEndpointFromAIOutput : searchServiceEndpoint

var searchConnectionId_final = empty(searchConnectionId) ? searchConnectionIdFromAIOutput : searchConnectionId

resource resolvedStorageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' existing = if (useStorageAccount) {
  name: resolvedStorageAccountName
  scope: rg
}

var storageAccountResourceId_final = useStorageAccount ? resolvedStorageAccount.id : ''

// If bringing an existing AI project, set up the log analytics workspace here
module logAnalytics 'core/monitor/loganalytics.bicep' = if (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision) {
  name: 'logAnalytics-${substring(uniqueString(deployment().name, seed), 0, 8)}'
  scope: rg
  params: {
    location: location
    tags: tags
    name: logAnalyticsWorkspaceResolvedName
  }
}

// If using Function App with existing AI project, deploy Application Insights
module functionAppApplicationInsights 'core/monitor/applicationinsights.bicep' = if (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision) {
  name: 'functionapp-appinsights-${substring(uniqueString(deployment().name, seed), 0, 8)}'
  scope: rg
  params: {
    location: location
    tags: tags
    name: '${abbrs.insightsComponents}${resourceToken}'
    logAnalyticsWorkspaceId: logAnalytics!.outputs.id
  }
}

var existingProjEndpoint = (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision) ? format('https://{0}.services.ai.azure.com/api/projects/{1}',split(azureExistingAIProjectResourceId, '/')[8], split(azureExistingAIProjectResourceId, '/')[10]) : ''

var projectResourceId = (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision)
  ? azureExistingAIProjectResourceId
  : ai!.outputs.projectResourceId

var projectEndpoint = (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision)
  ? existingProjEndpoint
  : ai!.outputs.aiProjectEndpoint

var resolvedApplicationInsightsName = !useApplicationInsights || !empty(azureExistingAIProjectResourceId)
  ? ''
  : !empty(applicationInsightsName) ? applicationInsightsName : '${abbrs.insightsComponents}${resourceToken}'

var applicationInsightsConnectionString = !empty(azureExistingAIProjectResourceId) && !alwaysReprovision
  ? functionAppApplicationInsights!.outputs.connectionString
  : (empty(azureExistingAIProjectResourceId) || alwaysReprovision) ? ai!.outputs.applicationInsightsConnectionString : ''

module monitoringMetricsContribuitorRoleAzureAIDeveloperRG 'core/security/appinsights-access.bicep' = if (!empty(resolvedApplicationInsightsName)) {
  name: 'monitoringmetricscontributor-role-azureai-developer-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    appInsightsName: resolvedApplicationInsightsName
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
  }
}

resource existingProjectRG 'Microsoft.Resources/resourceGroups@2021-04-01' existing = if (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision && contains(azureExistingAIProjectResourceId, '/')) {
  name: split(azureExistingAIProjectResourceId, '/')[4]
}

module userRoleAzureAIDeveloperBackendExistingProjectRG 'core/security/role.bicep' = if (!empty(azureExistingAIProjectResourceId) && !alwaysReprovision) {
  name: 'backend-role-azureai-developer-existing-project-rg'
  scope: existingProjectRG
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '64702f94-c441-49e6-a78b-ef80e0188fee' 
  }
}

//Container apps host and api
// Container apps host (including container registry)
module containerApps 'core/host/container-apps.bicep' = {
  name: 'container-apps'
  scope: rg
  params: {
    name: 'app'
    location: location
    containerRegistryName: '${abbrs.containerRegistryRegistries}${resourceToken}'
    tags: tags
    containerAppsEnvironmentName: 'containerapps-env-${resourceToken}'
    logAnalyticsWorkspaceName: empty(azureExistingAIProjectResourceId) || alwaysReprovision
      ? ai!.outputs.logAnalyticsWorkspaceName
      : logAnalytics!.outputs.name
  }
}

// API app
module api 'api.bicep' = {
  name: 'api'
  scope: rg
  params: {
    name: 'ca-api-${resourceToken}'
    location: location
    tags: tags
    identityName: '${abbrs.managedIdentityUserAssignedIdentities}api-${resourceToken}'
    containerAppsEnvironmentName: containerApps.outputs.environmentName
    azureExistingAIProjectResourceId: projectResourceId
    containerRegistryName: containerApps.outputs.registryName
    agentDeploymentName: agentDeploymentName
    searchConnectionName: searchConnectionName
    aiSearchIndexName: aiSearchIndexName
    searchServiceEndpoint: searchServiceEndpoint_final
    embeddingDeploymentName: embeddingDeploymentName
    embeddingDeploymentDimensions: embeddingDeploymentDimensions
    agentName: agentName
    agentID: agentID
    enableAzureMonitorTracing: enableAzureMonitorTracing
    otelInstrumentationGenAICaptureMessageContent: otelInstrumentationGenAICaptureMessageContent
    projectEndpoint: projectEndpoint
    searchConnectionId: searchConnectionId_final
    storageAccountResourceId: storageAccountResourceId_final
    blobContainerName: blobContainerName
    useAzureAISearch: useSearchService
    useStorageAccount: useStorageAccount
  }
}

// Function App managed identity (must be created before role assignments)
module functionAppIdentity 'core/security/user-assigned-identity.bicep' = {
  name: 'function-app-identity'
  scope: rg
  params: {
    name: '${abbrs.managedIdentityUserAssignedIdentities}func-${resourceToken}'
    location: location
    tags: tags
  }
}

// Function App role assignments (must happen before Function App creation)
module functionAppRoleStorageQueueDataContributor 'core/security/role.bicep' = {
  name: 'functionapp-role-storage-queue-data-contributor'
  scope: rg
  dependsOn: [ai]
  params: {
    principalType: 'ServicePrincipal'
    principalId: functionAppIdentity!.outputs.principalId
    roleDefinitionId: '974c5e8b-45b9-4653-ba55-5f855dd0fb88' // Storage Queue Data Contributor
  }
}

module functionAppRoleStorageBlobDataContributor 'core/security/role.bicep' = {
  name: 'functionapp-role-storage-blob-data-contributor'
  scope: rg
  dependsOn: [ai]
  params: {
    principalType: 'ServicePrincipal'
    principalId: functionAppIdentity!.outputs.principalId
    roleDefinitionId: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe' // Storage Blob Data Contributor
  }
}

module functionAppRoleStorageFileDataContributor 'core/security/role.bicep' = {
  name: 'functionapp-role-storage-file-data-contributor'
  scope: rg
  dependsOn: [ai]
  params: {
    principalType: 'ServicePrincipal'
    principalId: functionAppIdentity!.outputs.principalId
    roleDefinitionId: '69566ab7-960f-475b-8e7c-b3118f30c6bd' // Storage File Data Privileged Contributor
  }
}

// Function App for queue triggers
module functionApp 'core/host/function-app.bicep' = {
  name: 'function-app'
  scope: rg
  dependsOn: [
    ai
    functionAppApplicationInsights
    functionAppRoleStorageQueueDataContributor
    functionAppRoleStorageBlobDataContributor
    functionAppRoleStorageFileDataContributor
    userRoleStorageAccountContributorRG
    userRoleStorageBlobDataContributorRG
    userRoleStorageFileDataContributorRG
    userRoleStorageQueueDataContributorRG
  ]
  params: {
    name: !empty(functionAppName) ? functionAppName : 'func-${resourceToken}'
    location: location
    tags: tags
    appServicePlanName: 'plan-${resourceToken}'
    appServicePlanSku: 'EP1'
    storageAccountName: resolvedStorageAccountName
    applicationInsightsConnectionString: applicationInsightsConnectionString
    identityId: functionAppIdentity!.outputs.id
    runtime: 'python'
    runtimeVersion: '3.11'
  }
}


module userRoleAzureAIDeveloper 'core/security/role.bicep' = {
  name: 'user-role-azureai-developer'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '64702f94-c441-49e6-a78b-ef80e0188fee'
  }
}

module userCognitiveServicesUser  'core/security/role.bicep' = if (empty(azureExistingAIProjectResourceId)) {
  name: 'user-role-cognitive-services-user'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: 'a97b65f3-24c7-4388-baec-2e87135dc908'
  }
}

module userAzureAIUser  'core/security/role.bicep' = if (empty(azureExistingAIProjectResourceId)) {
  name: 'user-role-azure-ai-user'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '53ca6127-db72-4b80-b1b0-d745d6d5456d'
  }
}

module backendAzureAIUser  'core/security/role.bicep' = if (empty(azureExistingAIProjectResourceId)) {
  name: 'backend-role-azure-ai-user'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '53ca6127-db72-4b80-b1b0-d745d6d5456d'
  }
}

module backendCognitiveServicesUser  'core/security/role.bicep' = if (empty(azureExistingAIProjectResourceId)) {
  name: 'backend-role-cognitive-services-user'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: 'a97b65f3-24c7-4388-baec-2e87135dc908'
  }
}

module backendCognitiveServicesUser2  'core/security/role.bicep' = if (!empty(azureExistingAIProjectResourceId)) {
  name: 'backend-role-cognitive-services-user2'
  scope: existingProjectRG
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: 'a97b65f3-24c7-4388-baec-2e87135dc908'
  }
}


module backendRoleSearchIndexDataContributorRG 'core/security/role.bicep' = if (useSearchService) {
  name: 'backend-role-azure-index-data-contributor-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '8ebe5a00-799e-43f5-93ac-243d3dce84a7'
  }
}

module backendRoleSearchIndexDataReaderRG 'core/security/role.bicep' = if (useSearchService) {
  name: 'backend-role-azure-index-data-reader-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '1407120a-92aa-4202-b7e9-c0e197c71c8f'
  }
}

module backendRoleSearchServiceContributorRG 'core/security/role.bicep' = if (useSearchService) {
  name: 'backend-role-azure-search-service-contributor-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '7ca78c08-252a-4471-8644-bb5ff32d4ba0'
  }
}

module backendRoleStorageAccountContributorRG 'core/security/role.bicep' = if (useSearchService && useStorageAccount) {
  name: 'backend-role-storage-account-contributor-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '17d1049b-9a84-46fb-8f53-869881c3d3ab'
  }
}

module backendRoleStorageBlobDataContributorRG 'core/security/role.bicep' = if (useSearchService && useStorageAccount) {
  name: 'backend-role-storage-blob-data-contributor-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
  }
}

module userRoleSearchIndexDataContributorRG 'core/security/role.bicep' = if (useSearchService) {
  name: 'user-role-azure-index-data-contributor-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '8ebe5a00-799e-43f5-93ac-243d3dce84a7'
  }
}

module userRoleSearchIndexDataReaderRG 'core/security/role.bicep' = if (useSearchService) {
  name: 'user-role-azure-index-data-reader-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '1407120a-92aa-4202-b7e9-c0e197c71c8f'
  }
}

module userRoleSearchServiceContributorRG 'core/security/role.bicep' = if (useSearchService) {
  name: 'user-role-azure-search-service-contributor-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '7ca78c08-252a-4471-8644-bb5ff32d4ba0'
  }
}

module userRoleStorageAccountContributorRG 'core/security/role.bicep' = {
  name: 'user-role-storage-account-contributor-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '17d1049b-9a84-46fb-8f53-869881c3d3ab'
  }
}

module userRoleStorageBlobDataContributorRG 'core/security/role.bicep' = {
  name: 'user-role-storage-blob-data-contributor-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
  }
}

module userRoleStorageFileDataContributorRG 'core/security/role.bicep' = {
  name: 'user-role-storage-file-data-contributor-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '69566ab7-960f-475b-8e7c-b3118f30c6bd' // Storage File Data Privileged Contributor
  }
}

module userRoleStorageQueueDataContributorRG 'core/security/role.bicep' = {
  name: 'user-role-storage-queue-data-contributor-rg'
  scope: rg
  params: {
    principalType: principalTypeOverride
    principalId: principalIdOverride
    roleDefinitionId: '974c5e8b-45b9-4653-ba55-5f855dd0fb88' // Storage Queue Data Contributor
  }
}

module backendRoleAzureAIDeveloperRG 'core/security/role.bicep' = {
  name: 'backend-role-azureai-developer-rg'
  scope: rg
  params: {
    principalType: 'ServicePrincipal'
    principalId: api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
    roleDefinitionId: '64702f94-c441-49e6-a78b-ef80e0188fee'
  }
}

output AZURE_RESOURCE_GROUP string = rg.name

// Outputs required for local development server
output AZURE_TENANT_ID string = tenant().tenantId
output AZURE_EXISTING_AIPROJECT_RESOURCE_ID string = projectResourceId
output AZURE_AI_AGENT_DEPLOYMENT_NAME string = agentDeploymentName
output AZURE_AI_SEARCH_CONNECTION_NAME string = searchConnectionName
output AZURE_AI_EMBED_DEPLOYMENT_NAME string = embeddingDeploymentName
output AZURE_AI_SEARCH_INDEX_NAME string = aiSearchIndexName
output AZURE_AI_SEARCH_ENDPOINT string = searchServiceEndpoint_final
output AZURE_AI_EMBED_DIMENSIONS string = embeddingDeploymentDimensions
output AZURE_AI_AGENT_NAME string = agentName
output AZURE_EXISTING_AGENT_ID string = agentID
output AZURE_EXISTING_AIPROJECT_ENDPOINT string = projectEndpoint
output ENABLE_AZURE_MONITOR_TRACING bool = enableAzureMonitorTracing
output OTEL_INSTRUMENTATION_GENAI_CAPTURE_MESSAGE_CONTENT bool = otelInstrumentationGenAICaptureMessageContent
output STORAGE_ACCOUNT_RESOURCE_ID string = useStorageAccount ? storageAccountResourceId_final : ''
output AZURE_BLOB_CONTAINER_NAME string = useStorageAccount ? blobContainerName : ''
output USE_STORAGE_ACCOUNT bool = useStorageAccount

// Outputs required by azd for ACA
output AZURE_CONTAINER_ENVIRONMENT_NAME string = containerApps.outputs.environmentName
output SERVICE_API_IDENTITY_PRINCIPAL_ID string = api.outputs.SERVICE_API_IDENTITY_PRINCIPAL_ID
output SERVICE_API_NAME string = api.outputs.SERVICE_API_NAME
output SERVICE_API_URI string = api.outputs.SERVICE_API_URI
output SERVICE_API_ENDPOINTS array = ['${api.outputs.SERVICE_API_URI}']
output SEARCH_CONNECTION_ID string = searchConnectionId_final
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = containerApps.outputs.registryLoginServer

// Function App outputs
output SERVICE_FUNCTION_APP_NAME string = functionApp.outputs.name
output FUNCTION_APP_HOSTNAME string = functionApp.outputs.defaultHostname
output FUNCTION_APP_PRINCIPAL_ID string = functionApp.outputs.principalId
