param([Parameter(Mandatory)][string]$Archive, [string]$Wix='wix', [string]$Bal='WixToolset.Bal.wixext')
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=(Resolve-Path -LiteralPath $Archive).Path
$out=Join-Path (Split-Path $zip) 'OmniDeck-Setup.msi'
if(Test-Path $out){throw 'Use an empty output directory.'}
$temp=Join-Path ([IO.Path]::GetTempPath()) ("omnideck-msi-"+[guid]::NewGuid())
[IO.Compression.ZipFile]::ExtractToDirectory($zip,$temp)
$root=Join-Path $temp 'OmniDeck'
$version=(Get-Item "$root\OmniDeck.exe").VersionInfo.ProductVersion
function Get-Components([string]$directory){
    foreach($file in (Get-ChildItem -LiteralPath $directory -File)){
        $name=[Security.SecurityElement]::Escape($file.Name)
        $source=[Security.SecurityElement]::Escape($file.FullName)
        "<Component><File Source=""$source"" Name=""$name"" /></Component>"
    }
}
$xml=@"
<Wix xmlns="http://wixtoolset.org/schemas/v4/wxs">
  <Package Name="OmniDeck" Manufacturer="OmniDeck" Version="$version" UpgradeCode="6D41250C-71CE-45DA-A4E1-09FB28F13C52" Scope="perUser">
    <MajorUpgrade DowngradeErrorMessage="A newer version of OmniDeck is already installed." />
    <MediaTemplate EmbedCab="yes" CompressionLevel="medium" />
    <StandardDirectory Id="LocalAppDataFolder">
      <Directory Id="Programs" Name="Programs">
        <Directory Id="INSTALLDIR" Name="OmniDeck">
          $(Get-Components $root)
          <Directory Id="TOOLS" Name="tools">
            $(Get-Components "$root\tools")
          </Directory>
        </Directory>
      </Directory>
    </StandardDirectory>
    <StandardDirectory Id="ProgramMenuFolder">
      <Component Id="StartLink" Guid="B237C02B-4E3B-4D88-98A6-87B886E94F32">
        <Shortcut Id="OmniDeckLink" Name="OmniDeck" Target="[INSTALLDIR]OmniDeck.exe" WorkingDirectory="INSTALLDIR" />
        <RegistryValue Root="HKCU" Key="Software\OmniDeck" Name="StartMenu" Type="integer" Value="1" KeyPath="yes"/>
      </Component>
    </StandardDirectory>
    <CustomAction Id="LaunchOmniDeck" Directory="INSTALLDIR" ExeCommand="&quot;[INSTALLDIR]OmniDeck.exe&quot; --updated" Execute="immediate" Return="asyncNoWait" />
    <InstallExecuteSequence>
      <Custom Action="LaunchOmniDeck" After="InstallFinalize" Condition="NOT (REMOVE~=&quot;ALL&quot;) AND NOT OMNIDECK_NOLAUNCH" />
    </InstallExecuteSequence>
    <Feature Id="Main"></Feature>
  </Package>
</Wix>
"@
[xml]$doc=$xml
$ns=$doc.DocumentElement.NamespaceURI
$group=$doc.GetElementsByTagName('Feature')[0]
foreach($component in $doc.GetElementsByTagName('Component')){
    if(!$component.GetAttribute('Id')){$component.SetAttribute('Id','File_'+($component.File.Name -replace '[^a-zA-Z0-9_]','_'))}
    if($component.GetAttribute('Id') -ne 'StartLink'){
        $reg=$doc.CreateElement('RegistryValue',$ns)
        $reg.SetAttribute('Root','HKCU')
        $reg.SetAttribute('Key','Software\OmniDeck\Files')
        $reg.SetAttribute('Name',$component.GetAttribute('Id'))
        $reg.SetAttribute('Type','integer')
        $reg.SetAttribute('Value','1')
        $reg.SetAttribute('KeyPath','yes')
        [void]$component.AppendChild($reg)
        $component.SetAttribute('Guid',([guid]::new([System.Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes('OmniDeck/'+$component.GetAttribute('Id'))))).ToString())
    }
    $ref=$doc.CreateElement('ComponentRef',$ns)
    $ref.SetAttribute('Id',$component.GetAttribute('Id'))
    [void]$group.AppendChild($ref)
}

$doc.Save("$temp\Setup.wxs")
& $Wix build "$temp\Setup.wxs" -arch x64 -o $out -pdbtype none -intermediateFolder "$temp\obj"
if($LASTEXITCODE){throw 'MSI build failed'}
Get-FileHash $out
# The embedded MSI keeps Setup usable offline and without GitHub credentials.
$setup=Join-Path (Split-Path $zip) 'OmniDeck-Setup.exe'
$icon=Join-Path (Split-Path $PSScriptRoot) 'icon.ico'
& $Wix build "$PSScriptRoot\Bundle.wxs" -arch x64 -ext $Bal -d "Version=$version" -d "Msi=$out" -d "Icon=$icon" -out $setup -pdbtype none -intermediateFolder "$temp\bundle"
if($LASTEXITCODE){throw 'Offline installer build failed'}
Get-FileHash $setup
