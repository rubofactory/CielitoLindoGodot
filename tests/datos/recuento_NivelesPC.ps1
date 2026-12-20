# Recuento independiente de NivelesPC.csv para tests/test_formato_niveles.gd (tarea formato-niveles 2.4).
# Sigue las reglas de LevelManager.cargaNivelDesdeCsv del original con las funciones de .NET que usa el C#
# ([int]::TryParse, String.Split, String.TrimEnd), no con el código portado.
# Uso: powershell -File tests/datos/recuento_NivelesPC.ps1  (escribe tests/datos/recuento_NivelesPC.txt)
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$texto = [IO.File]::ReadAllText((Join-Path $raiz 'assets/Resources/NivelesPC.csv'))
$codigos = 'P','L','T','R','DR','D','S','G','CD','M1','SPWL','SPWR','POBB','POBS','POBL','POBR','PL','CP'
$niveles = [ordered]@{}
$numero = -1
foreach ($linea in $texto.Split([char]"`n")) {
	$data = $linea.Split([char]',')
	$n = 0
	if ([int]::TryParse($data[0], [ref]$n)) { $numero = $n }
	if ($numero -lt 1) { continue }
	$clave = "$numero"
	if (-not $niveles.Contains($clave)) {
		$c = [ordered]@{ fondo = 0 }
		foreach ($k in $codigos) { $c[$k] = 0 }
		$niveles[$clave] = $c
	}
	$c = $niveles[$clave]
	$len = [Math]::Min($data.Length, 15)
	for ($j = 1; $j -lt $len; $j++) {
		$c.fondo++
		$v = $data[$j].TrimEnd()
		# -ccontains: los códigos distinguen mayúsculas, como String.Equals del C# (las claves de $c no)
		if ($codigos -ccontains $v) { $c[$v]++ }
	}
}
$salida = @('nivel,fondo,' + ($codigos -join ','))
foreach ($n in $niveles.Keys) {
	$c = $niveles[$n]
	$salida += "$n," + (($c.Values | ForEach-Object { $_ }) -join ',')
}
$destino = Join-Path $PSScriptRoot 'recuento_NivelesPC.txt'
[IO.File]::WriteAllText($destino, ($salida -join "`n") + "`n")
"{0} niveles escritos en {1}" -f $niveles.Count, $destino
