import Link from "next/link";

export default function NotFound() {
  return (
    <div className="min-h-screen bg-gray-50 flex flex-col items-center justify-center p-4">
      <div className="text-center max-w-lg">
        <h1 className="text-9xl font-extrabold text-indigo-600 mb-4">404</h1>
        <h2 className="text-3xl font-bold text-gray-900 mb-6">Barbearia não encontrada</h2>
        <p className="text-lg text-gray-600 mb-8">
          A página que você está procurando não existe ou a barbearia não está cadastrada em nosso sistema.
          Verifique se o link está correto e tente novamente.
        </p>
        <Link 
          href="/" 
          className="inline-flex items-center justify-center px-6 py-3 border border-transparent text-base font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 transition-colors"
        >
          Voltar para o início
        </Link>
      </div>
    </div>
  );
}
