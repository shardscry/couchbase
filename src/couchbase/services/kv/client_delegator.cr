private module CouchBase::Services::KV::ClientDelegator
  macro delegate_to_client(conditional_checkout = :checkout)
    {% methods = [
         :get,
         :get_with_cas,
         :get_as,
         :set,
         :insert,
         :replace,
         :delete,
         :touch,
         :increment,
         :decrement,
       ] %}
    {% for method in methods %}
      {% checkout_method = method == :insert || method == :replace ? conditional_checkout : :checkout %}
      def {{ method.id }}(*args, **kwargs)
        {{ checkout_method.id }} do |client|
          client.{{ method.id }}(*args, **kwargs)
        end
      end
    {% end %}
  end
end
