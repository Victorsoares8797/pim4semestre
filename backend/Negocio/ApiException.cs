namespace Buillon.Negocio;

// Transporta uma falha esperada até o tratamento central de respostas HTTP.
public sealed class ApiException(int status, string message) : Exception(message)
{
    public int Status { get; } = status;
}
