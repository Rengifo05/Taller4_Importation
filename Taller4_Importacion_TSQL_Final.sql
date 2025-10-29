
   --CREAR BASE DE DATOS
  
IF DB_ID('DivisionPolitica') IS NULL
    CREATE DATABASE DivisionPolitica;
GO

USE DivisionPolitica;
GO



CREATE TABLE Continente(
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Nombre VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE TipoRegion(
    Id INT IDENTITY(1,1) PRIMARY KEY,
    TipoRegion VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE Pais(
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Nombre VARCHAR(150) NOT NULL UNIQUE,
    IdContinente INT NULL,
    IdTipoRegion INT NULL,
    Moneda VARCHAR(100) NULL,
    Mapa VARBINARY(MAX) NULL,
    Bandera VARBINARY(MAX) NULL,
    CONSTRAINT FK_Pais_Continente FOREIGN KEY (IdContinente) REFERENCES Continente(Id),
    CONSTRAINT FK_Pais_TipoRegion FOREIGN KEY (IdTipoRegion) REFERENCES TipoRegion(Id)
);

CREATE TABLE Region(
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Nombre VARCHAR(150) NOT NULL,
    IdPais INT NOT NULL,
    Area FLOAT NULL,
    Poblacion INT NULL,
    CONSTRAINT UQ_Region_Nombre_Pais UNIQUE (Nombre, IdPais),
    CONSTRAINT FK_Region_Pais FOREIGN KEY (IdPais) REFERENCES Pais(Id)
);

CREATE TABLE Ciudad(
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Nombre VARCHAR(150) NOT NULL,
    IdRegion INT NOT NULL,
    CapitalRegion BIT NOT NULL DEFAULT(0),
    CONSTRAINT UQ_Ciudad_Nombre_Region UNIQUE (Nombre, IdRegion),
    CONSTRAINT FK_Ciudad_Region FOREIGN KEY (IdRegion) REFERENCES Region(Id)
);
GO


--TABLA TEMPORAL PARA IMPORTAR CSV

IF OBJECT_ID('tempdb..#Japon') IS NOT NULL DROP TABLE #Japon;
CREATE TABLE #Japon(
    Prefectura VARCHAR(100) NOT NULL,
    Capital VARCHAR(100) NOT NULL,
    Area FLOAT NULL,
    Poblacion INT NULL
);
GO


  -- IMPORTAR DATOS DESDE CSV

BULK INSERT #Japon
FROM 'D:\Japon.csv'
WITH (
    DATAFILETYPE = 'char',
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    FIRSTROW = 2
);
GO

-- Verificar carga de datos
SELECT TOP 10 * FROM #Japon;
GO

 --INSERTAR INFORMACIÓN DEL PAÍS JAPÓN

BEGIN TRANSACTION;
BEGIN TRY
    DECLARE @IdPais INT, @IdTR INT, @IdC INT;

    -- TipoRegion
    SELECT @IdTR = Id FROM TipoRegion WHERE TipoRegion = 'Prefectura';
    IF @IdTR IS NULL
    BEGIN
        INSERT INTO TipoRegion (TipoRegion) VALUES ('Prefectura');
        SET @IdTR = SCOPE_IDENTITY();
    END

    -- Continente
    SELECT @IdC = Id FROM Continente WHERE Nombre = 'Asia';
    IF @IdC IS NULL
    BEGIN
        INSERT INTO Continente (Nombre) VALUES ('Asia');
        SET @IdC = SCOPE_IDENTITY();
    END

    -- País
    SELECT @IdPais = Id FROM Pais WHERE Nombre = 'Japón';
    IF @IdPais IS NULL
    BEGIN
        INSERT INTO Pais (Nombre, IdContinente, IdTipoRegion, Moneda)
        VALUES ('Japón', @IdC, @IdTR, 'Yen');
        SET @IdPais = SCOPE_IDENTITY();
    END

    -- Regiones
    INSERT INTO Region (Nombre, IdPais, Area, Poblacion)
    SELECT J.Prefectura, @IdPais, J.Area, J.Poblacion
    FROM #Japon J
    LEFT JOIN Region R ON R.Nombre = J.Prefectura AND R.IdPais = @IdPais
    WHERE R.Id IS NULL;

    -- Ciudades (capitales)
    INSERT INTO Ciudad (Nombre, IdRegion, CapitalRegion)
    SELECT J.Capital, R.Id, 1
    FROM #Japon J
    INNER JOIN Region R ON R.Nombre = J.Prefectura AND R.IdPais = @IdPais
    LEFT JOIN Ciudad C ON C.Nombre = J.Capital AND C.IdRegion = R.Id
    WHERE C.Id IS NULL;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;
GO


  --CONSULTA FINAL DE VERIFICACIÓN

SELECT 
    P.Nombre AS Pais,
    Cn.Nombre AS Continente,
    TR.TipoRegion,
    R.Nombre AS Region,
    R.Area,
    R.Poblacion,
    Ci.Nombre AS Ciudad,
    Ci.CapitalRegion
FROM Pais P
JOIN Continente Cn ON P.IdContinente = Cn.Id
JOIN TipoRegion TR ON P.IdTipoRegion = TR.Id
JOIN Region R ON P.Id = R.IdPais
JOIN Ciudad Ci ON R.Id = Ci.IdRegion
WHERE P.Nombre = 'Japón'
ORDER BY R.Nombre;
GO


  -- LIMPIEZA TEMPORAL

IF OBJECT_ID('tempdb..#Japon') IS NOT NULL DROP TABLE #Japon;
GO