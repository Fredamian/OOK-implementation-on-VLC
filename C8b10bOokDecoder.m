classdef C8b10bOokDecoder < AbstractDecoder
    
    properties (Access = private)
        parameters
    end
    
    methods
        function obj = C8b10bOokDecoder(parameters)
            obj.parameters = parameters;
        end
        
        function bits = decodeBaseBandSignal(obj, signalInput)
            
            if(mod(obj.parameters.resampleFactor,2) ~= 0)
                ME = MException('C8b10bOokDecoder:decodeBaseBandSignal', ...
                    "Error.");
                throw(ME);
            end

            % CORREÇÃO: Trata tanto objeto Signal quanto vetor numeric (double)
            if isa(signalInput, 'Signal')
                samples = signalInput.getSamples();
            elseif isnumeric(signalInput)
                samples = signalInput;
            else
                error('C8b10bOokDecoder: Entradas devem ser um objeto Signal ou um vetor numerico.');
            end

            % Cálculo do fator de reamostragem
            resampleFactor = obj.parameters.resampleFactor;
            
            % Integração sobre cada período de símbolo
            integratedSamples = intdump(samples, resampleFactor);
            
            v_th = mean(integratedSamples);
            rxBits = integratedSamples > v_th;

            % Garante que o comprimento seja múltiplo de 10 para o 8b/10b
            remainder = mod(length(rxBits), 10);
            if remainder ~= 0
                rxBits = rxBits(1:end-remainder);
            end
            
            % 8b10b decode
            [bits_info_rx, simbolos_invalidos] = decoder8b10b(rxBits);
            
            bits = bits_info_rx;
        end
    end
end