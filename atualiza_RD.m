%% =========================================================
%  ATUALIZA RUNNING DISPARITY
% ==========================================================

function RD_out = atualiza_RD(RD_in,codigo,Nbits)

    bits = inteiro_para_bits(codigo,Nbits);

    numero_uns = sum(bits);

    numero_zeros = Nbits - numero_uns;

    disparidade = numero_uns - numero_zeros;


    if disparidade == 0

        RD_out = RD_in;

    else

        RD_out = -RD_in;

    end

end