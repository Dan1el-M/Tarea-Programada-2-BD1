USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_AnadirUsuario]    Script Date: 18/10/2025 02:52:32 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE PROCEDURE [dbo].[SP_AnadirUsuario]
(
    @inUsername  VARCHAR(64),
    @inPassword  VARCHAR(32),
    @outCodigo   INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        IF (LEN(@inUsername)=0 OR LEN(@inPassword)=0)
        BEGIN
            SET @outCodigo = 50011; RETURN; -- datos vacíos
        END

        IF EXISTS (SELECT 1 FROM dbo.Usuario WHERE Username = @inUsername)
        BEGIN
            SET @outCodigo = 50004; RETURN; -- duplicado
        END

        -- Id no es IDENTITY, calculamos el siguiente
        DECLARE @nuevoId INT = ISNULL((SELECT MAX(Id) FROM dbo.Usuario), 0) + 1;

        INSERT INTO dbo.Usuario (Id, Username, [Password])
        VALUES (@nuevoId, @inUsername, @inPassword);

        SET @outCodigo = 0;
    END TRY
    BEGIN CATCH
        SET @outCodigo = 50008;
        IF OBJECT_ID('dbo.DBError','U') IS NOT NULL
            INSERT INTO dbo.DBError(UserName, Number, State, Severity, Line, [Procedure], [Message], DateTime)
            VALUES (SUSER_SNAME(), ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(),
                    ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());
    END CATCH
END;
GO

